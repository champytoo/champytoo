## Whether players are there for a match, and the matches that are played during another one.

import std/[options, os, sequtils]
import host/[computer, live_game, processor]
import original_saves/[addresses, fixture_reader, original_memory, record_tables]
import sim/[competition_ranks, fixtures, games, named_values, squads, teams]
import match_days, pairs, player, states, suites, walks

const
  (isAway, findCupBar, findBan) = (0x67D98'u32, 0x67B28'u32, 0x67A68'u32)
  playAnother = 0x53520'u32
  gamesMeanwhile = 4
  eligibilitiesAt = 0x8D ## of a player, a byte for each competition

func countPlayed(memory: OriginalMemory): int =
  memory.readFixtures(firstMatchDay).countIt(it.isPlayed)

proc lendFromArsenal(memory: OriginalMemory; team: ClubId) =
  ## Let somebody of the team belong to a club that a person leads.
  let id = memory.readClub(team).squad[0].get
  var player = memory.readPlayer(id)
  player.club = some(arsenal)
  memory.writePlayer(id, player)

proc vary(memory: OriginalMemory; id: PlayerId; number: int) =
  ## Let there be players of each kind: called up or not, banned now or later.
  var player = memory.readPlayer(id)
  player.callUp = notCalledUp.after(number mod 4)
  player.bans[domesticBan] = Ban(matches: number mod 3)
  if number mod 2 == 0: player.bans[domesticBan].start = some(Date(day: 12, month: 10, year: 1997))
  player.bans[europeanBan] = Ban(matches: number mod 2)
  memory.writePlayer(id, player)

proc askAboutCountries(computer: Computer; days: Slice[int]): seq[Note] =
  ## Who of the national teams is away on these days?
  let memory = computer.memory
  let game = memory.readGame
  result = @[]
  for day in days:
    memory.write(dayAt, uint8(day))
    var number = 0
    for team in ids(game.clubs):
      if not (game.isNational(team) or game.clubs[team].isUnder21): continue
      for id in game.clubs[team].squadPlayers:
        inc number
        if number mod 7 != 0 or game.players[id].club.isNone: continue
        memory.vary(id, number div 7)
        let answer = computer.call(isAway, {eax: int(id)}) and 0xFF
        result.add Note(what: $day & " " & $id, result: $answer)

proc makeCupsOfPlayoffs(memory: OriginalMemory) =
  ## Let the playoffs count as cups, as those of some countries do.
  let game = memory.readGame
  for id, competition in game.competitions:
    if not game.isPlayoff(id): continue
    var changed = competition
    changed.kind = domesticCup
    memory.writeCompetition(id, changed)

proc askAboutCups(computer: Computer): seq[Note] =
  ## Who may play in the cups and leagues?
  let memory = computer.memory
  memory.makeCupsOfPlayoffs
  let game = memory.readGame
  let teams = memory.readFixtures(firstMatchDay).mapIt(it.teams[homeSide])
  result = @[]
  for i, team in teams:
    for j, id in toSeq(game.clubs[team].squadPlayers):
      memory.vary(id, i + j)
      if j mod 3 == 0: # He is on loan, from a club that is often in the same competitions.
        var player = memory.readPlayer(id)
        (player.isOnLoan, player.loanClub, player.club) = (true, some(team), some(teams[^(i + 1)]))
        memory.writePlayer(id, player)
      for competition in ids(game.competitions):
        if (int(competition) + j) mod 5 != 0: continue
        let place = playerTable.start.listed +
          Address(int(id) * playerTable.size + eligibilitiesAt + int(competition))
        memory.write(place, uint8((i + j + int(competition)) mod 5))
        for (routine, registers) in [
            (findBan, @[(eax, int(id)), (edx, int(competition))]),
            (findBan, @[(eax, int(id)), (edx, -1)]),
            (findCupBar, @[(eax, int(id)), (edx, int(team)), (ebx, int(competition))])]:
          let answer = computer.call(routine, registers) and 0xFF
          result.add Note(what: $(routine, id, competition), result: $answer)

suite "players for a match":
  test "are away with their countries as in the original":
    for (month, days) in [("1997-10", 8 .. 12), ("1998-03", 22 .. 26), ("1998-04", 19 .. 23)]:
      let path = seasonFolder / month
      if fileExists(path):
        let pair = newPair(path)
        pair.doBoth(proc (computer: Computer): seq[Note] = computer.askAboutCountries(days))
        pair.compareEverything
      else: skip()

  test "are banned and cup tied as in the original":
    let path = seasonFolder / "1997-10"
    if fileExists(path):
      let pair = newPair(path)
      pair.doBoth(askAboutCups)
      pair.compareEverything
    else: skip()

suite "matches that are played meanwhile":
  test "are those that nobody wants to see":
    let pair = newPair(mainMenu)
    pair.goToFirstDay
    let ofNoInterest = pair.original.computer.memory.readFixtures(firstMatchDay).filterIt(
      arsenal notin it.teams)
    let first = ofNoInterest[0]
    for player in [pair.original, pair.port]:
      player.computer.memory.lendFromArsenal(first.teams[homeSide])
    pair.doBoth(proc (computer: Computer): seq[Note] =
      result = @[]
      for number in 1 .. gamesMeanwhile:
        computer.call(playAnother, noRegisters)
        let played = computer.memory.countPlayed
        result.add Note(what: "match " & $number, result: $played))
    check pair.port.computer.memory.countPlayed == gamesMeanwhile
    check not pair.port.computer.memory.readFixtures(firstMatchDay)[first.place].isPlayed
    pair.compareEverything(scratch = timesOfDay)
