## The end of a season for the players of a world: who gets better or worse, who retires, and the
## young player who comes for him.
##
## Hundreds of people change one after the other, and what happens to one can depend on those
## before.

import std/options
import ../../sim/players/[development, newcomers, season_review]
import ../../sim/start/profiles
import ../../sim/transfers/[contract_days, shortlists]
import ../../ui/languages
import ../../world/[bookkeeping, first_days]
import year_end

proc begin(ending: YearEnd; id: PlayerId) =
  ## Make up what a newcomer is like. Nothing is known of him from before.
  let people = ending.people
  ending.gone.incl int16(id)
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
    ending.people.market.signFirstContract(id, ending.random)

proc retire(ending: YearEnd; id: PlayerId) =
  ## Tell the person whom it concerns about a player who stops, and put another one in his place. No
  ## club wants him any more, and he is in no list of transfers.
  let team = ending.game.teamToTell(id)
  if team.isSome:
    ending.tell(describeRetirement(ending.game.players[id], team.get, ending.people.market.today))
  for club in ending.game.clubs.ids:
    if ending.game.isOnShortlist(id, club): ending.game.dropFromShortlist(club, id)
  ending.world.forgetTransfers(id)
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
  let reason = ending.game.decideRetirement(player, development, ending.random)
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

proc endForPlayers*(ending: YearEnd) =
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
