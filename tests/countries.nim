## A person who leads England, for the tests of national squads.

import std/options
import host/live_game
import original_saves/original_memory
import sim/games except Player
import sim/teams
import sim/countries/call_ups

const ledCountry = "England"

func findCountry*(game: Game): ClubId =
  for id, club in game.clubs:
    if club.englishLongName == ledCountry: return id
  raise newException(KeyError, ledCountry)

proc leadCountry*(memory: OriginalMemory) =
  ## Let the first of the people who play lead England, which has nobody in its squad yet.
  let game = memory.readGame
  let id = game.findCountry
  var country = game.clubs[id]
  country.manager = some(game.humans[HumanId(0)].manager)
  memory.writeClub(id, country)

func listGoodOnes*(game: Game): seq[PlayerId] =
  ## The English who are good enough for their country.
  const goodEnough = 100
  let country = game.findCountry
  result = @[]
  for id, player in game.players:
    if player.nation == some(country) and player.reputation > goodEnough: result.add id

proc nameSquad*(game: var Game; size, missing: int) =
  ## Name the last of the good ones for England, which misses some, and some others for the team
  ## below. A few have gone home.
  let (id, members) = (game.findCountry, game.listGoodOnes)
  game.clubs[id].missing = missing
  game.clubs[id].squadSize = size
  for i in 0 ..< size: game.clubs[id].squad[i] = some(members[^(i + 1)])
  for i, member in members:
    template player: untyped = game.players[member]
    player.callUp = if i >= members.len - size: inNationalTeam
                    elif i mod 3 == 0: inUnder21Team
                    elif i mod 8 == 1: sentHomeInjured
                    else: notCalledUp
    if i mod 4 == 0: player.daysInjured = 20

proc injureMany*(game: var Game) =
  ## Let every second player be out for some days: some of them until the first match of a
  ## tournament, others until a later one.
  const mostDays = 12
  for id in game.players.ids:
    if int(id) mod 2 == 0: game.players[id].daysInjured = 1 + int(id) div 2 mod mostDays

proc withdrawSome*(game: var Game) =
  ## Let some of those who are called up be injured, as the page of a player does it.
  const (every, daysOut) = (9, 60)
  var number = 0
  for id in game.players.ids:
    template player: untyped = game.players[id]
    if player.callUp notin {inNationalTeam, inUnder21Team}: continue
    inc number
    if number mod every != 0: continue
    player.callUp = sentHomeInjured
    player.daysInjured = daysOut
    for team in game.clubs.ids:
      if game.isNational(team) and game.clubs[team].isInSquad(id): inc game.clubs[team].missing
