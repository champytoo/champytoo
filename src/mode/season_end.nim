## The end of a season for the players: who gets better or worse, who retires, and the young player
## who comes for him. What it does to managers and clubs is in `season_end_managers.nim` and
## `season_end_clubs.nim`.
##
## Hundreds of people change one after the other, and what happens to one can depend on those
## before. Whoever keeps the game says how: that is a `SeasonEnd`.

import std/options
import ../sim/[contract_days, development, market, newcomers, season_review, shortlists]
import ../ui/[display, season_news]
import people
export development, display, market, people

type SeasonEnd* = ref object of RootObj
  people*: People

proc fail() {.noreturn.} = raise newException(CatchableError, "nobody is there to do this")

method lookAgain*(ending: SeasonEnd) {.base, gcsafe.} =
  ## Others may have changed anything.
  fail()

method showWork*(ending: SeasonEnd; work: string) {.base, gcsafe.} =
  ## Show what takes a while now.
  fail()

method showProgress*(ending: SeasonEnd; done, count: int) {.base, gcsafe.} = fail()

method store*(ending: SeasonEnd; player: PlayerId) {.base, gcsafe.} =
  ## Keep what has changed about somebody. The same for the others below.
  fail()

method store*(ending: SeasonEnd; club: ClubId) {.base, gcsafe.} = fail()

method store*(ending: SeasonEnd; manager: ManagerId) {.base, gcsafe.} = fail()

method storeUsualRating*(ending: SeasonEnd; rating: int) {.base, gcsafe.} = fail()

method storeRandom*(ending: SeasonEnd) {.base, gcsafe.} = fail()

method keepLevels*(ending: SeasonEnd; levels: Levels) {.base, gcsafe.} =
  ## Remember what all players could do before the end of the season.
  fail()

method takeLevels*(ending: SeasonEnd): Levels {.base, gcsafe.} =
  ## The same again, for the last time.
  fail()

method readNames*(ending: SeasonEnd; player: PlayerId) {.base, gcsafe.} =
  ## Find out the names that a page about a player needs.
  fail()

method tell*(ending: SeasonEnd; player: PlayerId; page: Message) {.base, gcsafe.} =
  ## Tell a person that a player retires.
  fail()

method giveName*(ending: SeasonEnd; player: PlayerId) {.base, gcsafe.} =
  ## Give a newcomer a name of his country.
  fail()

method forgetTransfers*(ending: SeasonEnd; player: PlayerId) {.base, gcsafe.} = fail()

method clearPast*(ending: SeasonEnd; player: PlayerId) {.base, gcsafe.} =
  ## Nothing is known of a newcomer from before.
  fail()

method begin*(ending: SeasonEnd; player: PlayerId) {.base, gcsafe.} =
  ## Make up what a newcomer is like.
  fail()

method release*(ending: SeasonEnd; player: PlayerId) {.base, gcsafe.} =
  ## Let a player go, to look for another club.
  fail()

method goOnAfter*(ending: SeasonEnd; rank, count: int) {.base, gcsafe.} =
  ## All is done with the player of this rank among so many.
  fail()

template game*(ending: SeasonEnd): untyped = ending.people.market.game

proc replace(ending: SeasonEnd; id: PlayerId) =
  ## Let a young player come for one who has retired.
  let people = ending.people
  template player: untyped = ending.game.players[id]
  ending.giveName(id)
  let (club, manager) = (player.club.get, player.manager)
  ending.game.leaveTeams(id)
  player.born = ending.game.drawBirth(id, ending.game.players.len, people.random)
  ending.game.joinFirstClub(id, people.random)
  ending.game.forgetPast(player)
  ending.store(id)
  for team in [club, player.club.get, player.nation.get]: ending.store(team)
  if manager.isSome: ending.store(manager.get)
  ending.clearPast(id)
  ending.begin(id)
  if ending.game.hasContract(player.club.get):
    people.market.signFirstContract(id, people.random)
    ending.store(id)

proc forget(ending: SeasonEnd; id: PlayerId) =
  ## No club wants a player any more who has retired, and he is in no list of transfers.
  for club in ending.game.clubs.ids:
    if not ending.game.isOnShortlist(id, club): continue
    ending.game.dropFromShortlist(club, id)
    ending.store(club)
  ending.forgetTransfers(id)

proc retire*(ending: SeasonEnd; id: PlayerId) =
  ## Tell the person whom it concerns about a player who stops, and put another one in his place.
  let team = ending.game.teamToTell(id)
  if team.isSome:
    ending.readNames(id)
    ending.tell(id, describeRetirement(ending.game.players[id], team.get,
                                       ending.people.market.today))
  ending.forget(id)
  ending.replace(id)

proc develop(ending: SeasonEnd; id: PlayerId; rank: int) =
  ## All that the end of a season does to a player.
  let people = ending.people
  var player = ending.game.players[id]
  let age = player.age(people.market.today)
  let development = player.develop(age, rank, ending.game.players.len, people.random)
  let reason = ending.game.decideRetirement(player, development, people.random)
  player.isMarked = true
  ending.game.players[id] = player
  ending.store(id)
  if reason != staysInGame: ending.retire(id)
  elif ending.game.isGivenUp(player, development): ending.release(id)

proc rankTheRest*(ending: SeasonEnd): seq[PlayerId] =
  ## All players for whom the season has not ended yet, from the best.
  result = @[]
  for id in ending.game.players.rankBySeason(ending.game.usualRating):
    if not ending.game.players[id].isMarked: result.add id

proc develop*(ending: SeasonEnd; ranking: seq[PlayerId]; first = 0) =
  ## Go through these players, of whom the first one has that rank among all.
  for number, id in ranking:
    let rank = first + number
    ending.develop(id, rank)
    ending.goOnAfter(rank, ending.game.players.len)
  ending.storeRandom

proc review*(ending: SeasonEnd) =
  ## See how the season was, before anybody changes.
  ending.lookAgain
  ending.showWork("Reset Shortlists")
  ending.game.forgetWishes
  for id in ending.game.clubs.ids: ending.store(id)
  ending.showWork("Assessing Players")
  ending.keepLevels(ending.game.noteLevels)
  let count = ending.game.players.len
  for number in 0 ..< count: ending.showProgress(number, count)
  for player in ending.game.players.items.mitems: player.isMarked = false
  for id in ending.game.players.ids: ending.store(id)
  ending.game.usualRating = ending.game.players.averageRating(ending.game.usualRating)
  ending.storeUsualRating(ending.game.usualRating)
  ending.showWork("Retiring/Updating Players")

proc shareOutAll*(ending: SeasonEnd) =
  ## Share out again among all players what they could do before, in their new order.
  ending.lookAgain
  ending.showWork("Sorting Players")
  let before = ending.takeLevels
  for player in ending.game.players.items.mitems: player.isMarked = false
  for skill in SharedSkill:
    for group in TalentGroup:
      let shared = ending.game.listLevels(group, skill).shareOut(before[skill][group])
      for number, (id, level) in shared:
        ending.game.players[id].setLevel(skill, level)
        ending.game.players[id].isMarked = true
        ending.showProgress(number, before[skill][group].len)
  for id in ending.game.players.ids:
    ending.game.players[id].updateUsualLevel
    ending.store(id)
