## The end of a season in a world.

import std/[options, sequtils]
import ../mode/[season_end_clubs, season_end_managers]
import ../sim/[boards, moves, new_names, new_players, profiles]
import ../ui/[board_comments, season_news]
import ../world/[bookkeeping, first_days, guests]
import own_club_days, own_people

type OwnSeasonEnd = ref object of SeasonEnd
  levels: Levels
  names: seq[KnownName] ## that somebody new can get, once somebody needs one
  gone: set[int16] ## the numbers of players whose place somebody else has by now

template own(ending: OwnSeasonEnd): OwnPeople = OwnPeople(ending.people)

template world(ending: OwnSeasonEnd): World = ending.own.world

method lookAgain(ending: OwnSeasonEnd) = ending.people.market.lookAgain

method showWork(ending: OwnSeasonEnd; work: string) =
  let page = describeSeasonEnd(ending.game.season, work)
  ending.own.offMarket: ending.own.display.showBusy(page)

method showProgress(ending: OwnSeasonEnd; done, count: int) = discard ## It does not take long.

# Whatever changes is where it belongs.

method store(ending: OwnSeasonEnd; player: PlayerId) = discard

method store(ending: OwnSeasonEnd; club: ClubId) = discard

method store(ending: OwnSeasonEnd; manager: ManagerId) = discard

method storeUsualRating(ending: OwnSeasonEnd; rating: int) = discard

method storeRandom(ending: OwnSeasonEnd) = discard

method keepLevels(ending: OwnSeasonEnd; levels: Levels) = ending.levels = levels

method takeLevels(ending: OwnSeasonEnd): Levels = move ending.levels

method goOnAfter(ending: OwnSeasonEnd; rank, count: int) = discard
  ## Nobody can save the game before the season has ended for all.

method remember(ending: OwnSeasonEnd; next: ManagerId) = discard

# Players

proc tell(ending: OwnSeasonEnd; page: Message) =
  ending.own.whileOthersAct: ending.own.display.tell(page)

method readNames(ending: OwnSeasonEnd; player: PlayerId) = discard

method tell(ending: OwnSeasonEnd; player: PlayerId; page: Message) = ending.tell(page)

proc drawName(ending: OwnSeasonEnd; nation: ClubId): tuple[first, second: string] =
  ## A name that somebody from a country could have.
  let world = ending.world
  if ending.names.len == 0: ending.names = world.names.names.map(toKnownName)
  let whim = ending.game.clubs[nation].whim
  let homes = ending.game.listHomes
  let first = listSomeNames(ending.names, homes, nation, whim, firstName, ending.people.random)
  let choice = NameChoice(first: first, family: listSomeNames(
    ending.names, homes, nation, whim, familyName, ending.people.random))
  let drawn = choice.drawNames(ending.names, proc (place: int): string =
    world.names.names[place].text, ending.people.random)
  (world.names.names[drawn.first].text, world.names.names[drawn.family].text)

method giveName(ending: OwnSeasonEnd; player: PlayerId) =
  template newcomer: untyped = ending.game.players[player]
  (newcomer.firstName, newcomer.secondName) = ending.drawName(newcomer.nation.get)

method forgetTransfers(ending: OwnSeasonEnd; player: PlayerId) =
  ending.world.forgetTransfers(player)

method clearPast(ending: OwnSeasonEnd; player: PlayerId) =
  ending.gone.incl int16(player)
  reset ending.world.playerAnnals[player]

method begin(ending: OwnSeasonEnd; player: PlayerId) =
  let people = ending.own
  let others = Others(count: ending.game.players.len, look: proc (id: PlayerId): Profile =
    people.market.game.profile(id))
  discard ending.world.beginPlayer(people.market, player, others, people.books, isNewcomer = true,
                                   forgottenPrime in people.mistakes,
                                   people.random)
  ending.lookAgain

method release(ending: OwnSeasonEnd; player: PlayerId) =
  let people = ending.own
  people.market.release(player, ending.game.freeTransfer.get, people.books)
  people.whileOthersAct: people.showNews

# Managers

method partWithManager(ending: OwnSeasonEnd; club: ClubId) =
  ending.tell(ending.game.tellRetirement(club))
  ending.game.dismiss(club)
  ending.lookAgain

method giveName(ending: OwnSeasonEnd; manager: ManagerId) =
  template newcomer: untyped = ending.game.managers[manager]
  (newcomer.firstName, newcomer.secondName) = ending.drawName(newcomer.nation.get)

method takeName(ending: OwnSeasonEnd; manager: ManagerId; player: PlayerId) =
  template newcomer: untyped = ending.game.managers[manager]
  let known {.cursor.} = ending.game.players[player]
  (newcomer.firstName, newcomer.secondName) = (known.firstName, known.secondName)

method clearPast(ending: OwnSeasonEnd; manager: ManagerId) =
  ending.world.managerNotes[manager].setLen(0)

method readCareer(ending: OwnSeasonEnd; player: PlayerId): Career =
  result = ending.world.playerAnnals[player].career
  result.noteSeason(ending.game, ending.game.players[player])

method findSkills(ending: OwnSeasonEnd; player: PlayerId): Player =
  if strangersSkills in ending.own.mistakes: Player() else: ending.game.players[player]

# Clubs

method readCrowds(ending: OwnSeasonEnd; club: ClubId): Crowds =
  ending.world.clubAnnals[club].season.records.crowds

method tell(ending: OwnSeasonEnd; club: ClubId; about: YearPage; page: Message) =
  ending.tell(page)

proc endSeason*(people: OwnPeople) =
  ## Let everybody be a year older.
  let ending = OwnSeasonEnd(people: people)
  people.onNewMarket:
    ending.review
    ending.develop(ending.rankTheRest)
    ending.shareOutAll
    ending.showWork("Updating Managers")
    ending.endForManagers
    ending.showWork("Updating Teams")
    ending.endForClubs
  people.world.letGo(ending.gone)
  people.planAllSquads
  people.world.game.isCloseSeason = true
