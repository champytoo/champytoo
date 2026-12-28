## Countries for the tests of national squads: the day it is, and a person who leads England.

import std/options
import host/live_game
import original_saves/[addresses, original_memory]
import sim/games except Player
import sim/[call_ups, teams]
import pairs, player

const
  dateAt = [0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed]
  weekdayAt = 0xA44970'u32.listed
  firstYear = 1900
  ledCountry = "England"

proc goTo*(memory: OriginalMemory; date: Date) =
  for i, part in [date.day, date.month, date.year - firstYear]:
    memory.write(dateAt[i], uint8(part))
  memory.write(weekdayAt, uint8(ord(date.weekday) + 1))

proc goTo*(pair: Pair; date: Date) =
  for player in [pair.original, pair.port]: player.computer.memory.goTo(date)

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

proc nameSquad*(pair: Pair; size, missing: int) =
  ## Name the last of the good ones for England, which misses some, and some others for the team
  ## below.
  for player in [pair.original, pair.port]:
    let memory = player.computer.memory
    let game = memory.readGame
    let (id, members) = (game.findCountry, game.listGoodOnes)
    var country = game.clubs[id]
    country.missing = missing
    country.squadSize = size
    for i in 0 ..< size: country.squad[i] = some(members[^(i + 1)])
    memory.writeClub(id, country)
    for i, member in members:
      var other = game.players[member]
      if i >= members.len - size: other.callUp = inNationalTeam
      elif i mod 3 == 0: other.callUp = inUnder21Team
      if i mod 4 == 0: other.daysInjured = 20
      memory.writePlayer(member, other)

proc withdrawSome*(memory: OriginalMemory) =
  ## Let some of those who are called up be injured, as the page of a player does it.
  const (every, daysOut) = (9, 60)
  let game = memory.readGame
  var number = 0
  for id, member in game.players:
    if member.callUp notin {inNationalTeam, inUnder21Team}: continue
    inc number
    if number mod every != 0: continue
    var injured = member
    injured.callUp = sentHomeInjured
    injured.daysInjured = daysOut
    memory.writePlayer(id, injured)
    for team, club in game.clubs:
      if game.isNational(team) and club.isInSquad(id):
        var other = memory.readClub(team)
        inc other.missing
        memory.writeClub(team, other)
