## The end of a season for all of a world: its players, its managers, its clubs and its books.

import std/[options, sequtils]
import ../../sim/teams
import ../../sim/clubs/[club_records, club_years]
import ../../sim/managers/[boards, manager_years]
import ../../sim/players/[development, new_players, profiles]
import ../../sim/start/first_day
import ../../sim/transfers/[contract_days, deals, shortlists]
import ../../ui/[board_news, competition_news, display, languages, notices]
import ../../world/[bookkeeping, creation, guests, record_books, worlds]
import ../[doors, everybody]
import ../managers/manager_pages
import club_days

export display, everybody, competition_news

# --- Pages and names ---
# What the parts below share: the pages about the end of a season, and names for those who are new.

type YearEnd* = ref object
  people*: People
  gone: seq[PlayerId] ## Somebody else has their place by now.
  names: seq[KnownName] ## that somebody new can get, once somebody needs one

template game(ending: YearEnd): untyped = ending.people.market.game

template world(ending: YearEnd): World = ending.people.world

template random(ending: YearEnd): untyped = ending.people.random

proc showWork(ending: YearEnd; work: string) =
  ## Show what takes a while now.
  let page = describeSeasonEnd(ending.game.season, work)
  ending.people.offMarket: ending.people.display.showBusy(page)

proc tell(ending: YearEnd; page: Message) =
  ending.people.whileOthersAct: ending.people.display.tell(page)

proc drawName(ending: YearEnd; nation: ClubId): tuple[first, second: string] =
  ## A name that somebody from a country could have.
  template known: untyped = ending.world.names.names
  if ending.names.len == 0: ending.names = known.map(toKnownName)
  template personality: untyped = ending.game.clubs[nation].personality
  let homes = ending.game.listHomes
  let first = listSomeNames(ending.names, homes, nation, personality, firstName, ending.random)
  let choice = NameChoice(first: first, family: listSomeNames(
    ending.names, homes, nation, personality, familyName, ending.random))
  let drawn = choice.drawNames(ending.names, proc (place: int): string = known[place].text,
                               ending.random)
  (known[drawn.first].text, known[drawn.family].text)

# --- Player years ---
# Who gets better or worse, who retires, and the young player who comes for him.
#
# Hundreds of people change one after the other, and what happens to one can depend on those
# before.

proc begin(ending: YearEnd; id: PlayerId) =
  ## Make up what a newcomer is like. Nothing is known of him from before.
  let people = ending.people
  ending.gone.add id
  reset ending.world.playerAnnals[id]
  let others = Others(count: ending.game.players.len, look: proc (id: PlayerId): Profile =
    people.market.game.profile(id))
  discard ending.world.beginPlayer(people.market, id, others, people.books, isNewcomer = true,
                                   people.misjudged, people.random)
  people.market.lookAgain

proc replace(ending: YearEnd; id: PlayerId) =
  ## Let a young player come for one who has retired.
  template player: untyped = ending.game.players[id]
  (player.firstName, player.secondName) = ending.drawName(player.nation.get)
  ending.game.leaveTeams(id)
  player.born = ending.game.drawBirth(id, ending.game.players.len, ending.random)
  ending.game.joinFirstClub(id, ending.random)
  ending.game.forgetPast(player)
  ending.begin(id)
  if ending.game.hasContract(player.club.get):
    ending.people.market.signNewcomer(id, ending.random)

proc announce(ending: YearEnd; id: PlayerId; team: ClubId) =
  ## Tell the manager of a team that a player stops.
  ending.tell(describeRetirement(ending.game.players[id], team, ending.people.market.today))

proc loseHope(ending: YearEnd; id: PlayerId; told: Option[ClubId]) =
  ## No club can have a player any more who stops. Tell the people who wanted him, and drop all bids
  ## for him. In the original they were for the young player who came in his place.
  let keepsBids = inheritedBids in ending.people.kept
  let hearsOfWanted = endlessCareers notin ending.people.kept
  template deals: untyped = ending.people.market.deals
  let bidders = if keepsBids: @[] else: deals.listBidders(id)
  for club in ending.game.clubs.ids:
    let isWanted = ending.game.isOnShortlist(id, club)
    if (isWanted and hearsOfWanted or club in bidders) and some(club) != told and
        ending.game.isLedByHuman(club):
      ending.announce(id, club)
    if isWanted: ending.game.dropFromShortlist(club, id)
  if not keepsBids: deals.dropRetired(id)

proc retire(ending: YearEnd; id: PlayerId) =
  ## Tell the person whom it concerns about a player who stops, and put another one in his place.
  let team = ending.game.teamToTell(id)
  if team.isSome: ending.announce(id, team.get)
  ending.loseHope(id, told = team)
  ending.world.closeTransfers(ending.game, id, ending.people.kept)
  ending.replace(id)

proc release(ending: YearEnd; id: PlayerId) =
  ## Let a player go, to look for another club.
  let people = ending.people
  people.market.release(id, ending.game.freeTransfer.get, people.books)
  people.whileOthersAct: people.showNews

proc develop(ending: YearEnd; id: PlayerId; rank: int) =
  ## All that the end of a season does to a player.
  var player = ending.game.players[id]
  let age = player.age(ending.people.market.today)
  let development = player.develop(age, rank, ending.game.players.len, ending.random)
  let reason = ending.game.decideRetirement(player, development, ending.people.kept,
                                            ending.random)
  player.isMarked = true
  ending.game.players[id] = player
  if reason != staysInGame: ending.retire(id)
  elif ending.game.isGivenUp(player, development): ending.release(id)

proc unmarkAll(game: var Game) =
  for player in game.players.items.mitems: player.isMarked = false

proc shareOut(game: var Game; before: Levels) =
  ## Share out again among all players what they could do before, in their new order.
  game.unmarkAll
  for skill in SharedSkill:
    for group in TalentGroup:
      for (id, level) in game.listLevels(group, skill).shareOut(before[skill][group]):
        game.players[id].setLevel(skill, level)
        game.players[id].isMarked = true
  for player in game.players.items.mitems: player.updateUsualLevel

proc endForPlayers(ending: YearEnd) =
  ## See how the season was before anybody changes, and go through all players, from the best.
  ending.showWork(tr"Reset Shortlists")
  ending.game.forgetWishes
  ending.showWork(tr"Assessing Players")
  let before = ending.game.noteLevels
  ending.game.unmarkAll
  ending.game.usualRating = ending.game.players.averageRating(ending.game.usualRating)
  ending.showWork(tr"Retiring/Updating Players")
  for rank, id in ending.game.players.rankBySeason(ending.game.usualRating):
    ending.develop(id, rank)
  ending.people.market.lookAgain
  ending.showWork(tr"Sorting Players")
  ending.game.shareOut(before)

# --- Manager years ---
# Who becomes known, who retires, and who comes for him.

proc leave(ending: YearEnd; id: ManagerId; club: ClubId) =
  ## Tell everybody that the manager of a club retires, and leave it without one. The database has
  ## two managers for some clubs. Only one of them has the job, and it stays his when the other one
  ## retires.
  let present = ending.game.clubs[club].manager
  if present.isNone or present != some(id) and
      mistakenRetirement notin ending.people.kept: return
  ending.tell(ending.game.tellRetirement(club))
  ending.game.dismiss(club)
  ending.people.market.lookAgain

proc letTakeOver(ending: YearEnd; id: ManagerId; player: PlayerId) =
  ## Let a player become a manager, who is called as before.
  template manager: untyped = ending.game.managers[id]
  template known: untyped = ending.game.players[player]
  var career = ending.world.playerAnnals[player].career
  career.noteSeason(ending.game, known)
  (manager.firstName, manager.secondName) = (known.firstName, known.secondName)
  let skilled = if strangersSkills in ending.people.kept: Player() else: known
  ending.game.takeOver(id, player, career, skilled, ending.random)

proc letSomebodyCome(ending: YearEnd; id: ManagerId) =
  ## Put somebody new in the place of a manager, of whom nothing is known.
  template manager: untyped = ending.game.managers[id]
  let nation = manager.nation.get
  (manager.firstName, manager.secondName) = ending.drawName(nation)
  ending.game.begin(id, ending.random)
  ending.world.managerNotes[id].setLen(0)
  manager.monthPoints = 0
  let former = ending.game.findFormerPlayer(nation, ending.game.players.len, ending.random)
  if former.isSome: ending.letTakeOver(id, former.get)

proc endForManagers*(ending: YearEnd) =
  ## Go through all managers.
  ending.showWork(tr"Updating Managers")
  for id in ending.game.managers.ids:
    template manager: untyped = ending.game.managers[id]
    manager.updateReputation(ending.game.isUnseen(manager) and
                             forgottenManagers notin ending.people.kept)
    if manager.decidesToRetire(ending.game.seasonsBegun, ending.random):
      if manager.club.isSome: ending.leave(id, manager.club.get)
      ending.letSomebodyCome(id)
      ending.game.completeManager(id, ending.random)
    inc manager.yearsInGame

# --- Club years ---
# Money from the owners of clubs, and more seats in their grounds.

proc build(ending: YearEnd; id: ClubId) =
  ## Let a club enlarge its ground if it has to, which is the last that happens to it.
  if not ending.game.mayBuild(id): return
  let crowds = ending.world.clubAnnals[id].season.records.crowds
  let growth = ending.game.enlargeGround(id, crowds, ending.random)
  if growth.isSome and ending.game.isLedByHuman(id):
    ending.tell(describeGrowth(ending.game.clubs[id], id, growth.get))

proc endForClubs(ending: YearEnd) =
  ## Go through all clubs.
  ending.showWork(tr"Updating Teams")
  for id in ending.game.clubs.ids:
    template club: untyped = ending.game.clubs[id]
    club.beginYear
    if ending.game.isNational(id): continue
    ending.game.supportReserves(id)
    let gift = ending.game.receiveGift(id, ending.random)
    if gift > 0 and ending.game.isLedByHuman(id): ending.tell(describeGift(club, id, gift))
    ending.build(id)

# --- Closing books ---
# On the last day, what players and clubs have done goes to their pasts, and this season is empty
# again.

proc closeBook(world: World; club: ClubId; display: Display) =
  ## Look for records, and put the season to the other ones of a club.
  let news = News()
  world.noteBest(club, news)
  news.show(display)
  world.closeSeason(club)

proc closeBooks*(world: World; display: Display; doors: Doors) =
  ## Let all that was counted this season become the past.
  display.showBusy(Message(heading: gameName, text: tr"Updating (pre-season)", isLine: true),
                   noticeableTime)
  for player in world.game.players.ids:
    world.playerAnnals[player].career = world.careerNow(player)
  for club in world.game.clubs.ids: world.closeBook(club, display)
  doors.enterHallOfFame(world.game.listPeople)
  world.closeEuropeanSeason
  inc world.game.seasonsBegun

# --- The whole end ---
# All of that together, except for the books. They are closed later, when the year is over.

proc letYearPass*(people: People) =
  ## Let everybody be a year older.
  let ending = YearEnd(people: people)
  people.onNewMarket:
    ending.endForPlayers
    ending.endForManagers
    ending.endForClubs
  people.world.letGo(ending.gone)
  people.world.game.isCloseSeason = true

proc endSeason*(people: People) =
  ## The same, and let all clubs think about the next season.
  people.letYearPass
  people.letClubsPlan
