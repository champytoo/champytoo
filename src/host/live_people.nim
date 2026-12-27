## Everybody in the game in progress, for rules about players that change them one after the other.

import ../sim/[market, profiles, random]
export random
import computer, followed_game, guest_memory, live_game, live_random

type LivePeople* = ref object
  ## They are only brought up to date from time to time. What the rules change has to be stored.
  computer*: Computer
  followed: FollowedGame
  market*: Market ## without the names of anybody
  random*: Random

template memory*(people: LivePeople): GuestMemory = people.computer.memory

proc newLivePeople*(computer: Computer): LivePeople =
  LivePeople(computer: computer, followed: computer.memory.followGame)

proc refresh*(people: LivePeople) =
  ## See what others have changed. The talks between clubs do not matter for the rules here.
  people.random = people.memory.readRandom
  if people.market.game.clubs.len == people.memory.count(clubTable):
    people.followed.refresh(people.market.game)
    people.market.lookAgain
    return
  var game: Game
  people.followed.refresh(game)
  let towns = newSeq[string](game.clubs.len) # nor does it matter who comes from the same one
  people.market = openMarket(game, towns, nil)

proc refresh*(people: LivePeople; market: var Market) =
  ## The same in the middle of a rule, which goes on with its own random numbers.
  people.followed.refresh(market.game)

proc store*(people: LivePeople; id: PlayerId) =
  people.followed.storePlayer(people.market.game, id)

proc store*(people: LivePeople; id: ClubId) = people.followed.storeClub(people.market.game, id)

proc store*(people: LivePeople; id: ManagerId) =
  people.followed.storeManager(people.market.game, id)

proc storeRandom*(people: LivePeople) = people.memory.writeRandom(people.random)

proc readNames*(people: LivePeople; id: PlayerId) =
  ## Find out the names that a text about a player may need. Usually nobody knows them here.
  template game: untyped = people.market.game
  game.players[id] = people.memory.readPlayer(id)
  for club in [game.players[id].club, game.players[id].loanClub, game.players[id].nation]:
    if club.isSome: game.clubs[club.get] = people.memory.readClub(club.get)

proc others*(people: LivePeople): Others =
  ## All players, to compare somebody with.
  Others(count: people.memory.countPlayers, look: proc (id: PlayerId): Profile =
    {.cast(noSideEffect).}: people.market.game.profile(id)) # the rules see only the answer
