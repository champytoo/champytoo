## Whom a board wants as its new manager, by the port's rules against the original's.

import std/[options, os]
import host/[boards_bridge, computer, fraction_calls, job_market_bridge, live_game, manager_careers,
             processor]
import original_saves/[addresses, original_memory, random_reader]
import sim/[career_notes, games, named_values, teams]
import pairs, player, states, suites, walks

const
  beginsChoice = 0x50E6B'u32
  luckAt = 0x14'u32 ## from `esp`: what is left there from something else
  seasonsBegunAt = 0xA44978'u32.listed
  hasLeftAt = 0x51678'u32
  dismissal = 2
  # Seasons that have gone by since managers were dismissed, and which month to choose in.
  cases = {0: "1997-08", 5: "1997-11", 13: "1998-02", 24: "1998-05"}

type Favorite = enum
  ## Whom many would want at a turn, if nothing spoke against him.
  anybody, whoStillPlays, whoLostHisJob, stranger

func isMeant(favorite: Favorite; manager: Manager; game: Game): bool =
  case favorite
  of anybody: false
  of whoStillPlays: manager.player.isSome
  of whoLostHisJob: manager.club.isNone
  of stranger: not game.isPlayed(manager.nation.get)

func findNeighbor(game: Game; team: ClubId): Option[ClubId] =
  let club = game.clubs[team]
  for id, other in game.clubs:
    if id != team and other.town == club.town and other.nation == club.nation: return some(id)
  none(ClubId)

func listReserves(game: Game; nation: Option[ClubId]): seq[PlayerId] =
  ## Players of a country's clubs who would go for less than others.
  result = @[]
  for id, club in game.clubs:
    if club.nation == nation and not club.isNational and club.squadSize > 16:
      result.add club.squad[16].get

proc mix(memory: OriginalMemory; turn: int; team: ClubId) =
  ## Give managers all that the board of a team may ask for, so that each reason decides at some
  ## turns.
  let game = memory.readGame
  let neighbor = game.findNeighbor(team)
  let reserves = game.listReserves(game.clubs[team].nation)
  let favorite = low(Favorite).after(turn mod 4)
  for id, manager in game.managers:
    let number = int(id) + turn * 7
    var other = manager
    other.reputation = 40 + number * 37 mod 110
    if number mod 4 == 0: other.favoriteClub = none(ClubId)
    if number mod 9 == 0: other.favoriteClub = other.club
    if number mod 3 == 0 and neighbor.isSome: other.lastClub = neighbor
    if number mod 5 == 0 and manager.human.isNone and reserves.len > 0:
      other.player = some(reserves[number mod reserves.len])
    other.yearsInGame = number mod 6
    if favorite.isMeant(other, game): other.reputation += 50
    memory.writeManager(id, other)

proc vary(memory: OriginalMemory) =
  ## Let teams be more and less content, since longer and shorter times.
  for id, club in memory.readGame.clubs:
    var other = club
    other.monthsInCharge = int(id) mod 40
    other.confidence = int(id) * 53 mod 9000
    memory.writeClub(id, other)

proc noteDismissal(computer: Computer; team: ClubId) =
  ## Write into the career of a team's manager that he had to go.
  let number = float(int(team)).halves
  computer.call(noteInCareerAt, [], int(team), dismissal, number[0], number[1])

proc loseJob(computer: Computer; team: ClubId; id: ManagerId; isForgotten: bool) =
  ## Dismiss a manager. If that is forgotten, only his notes keep him from the same job.
  computer.noteDismissal(team)
  computer.call(dismissAt, {eax: int(team)})
  var manager = computer.memory.readManager(id)
  if isForgotten: manager.lastClub = none(ClubId)
  computer.memory.writeManager(id, manager)

proc chooseForMany(seasons: int): proc (computer: Computer): seq[Note] {.gcsafe.} =
  result = proc (computer: Computer): seq[Note] =
    let memory = computer.memory
    let game = memory.readGame
    var teams: seq[ClubId]
    for id, club in game.clubs:
      if club.manager.isNone or not game.isPlayed(id) or game.isLedByHuman(id): continue
      let every = if game.findNeighbor(id).isSome: 3 else: 5
      if club.isNational or int(id) mod every == 0: teams.add id
    for i, team in teams:
      computer.loseJob(team, game.clubs[team].manager.get, isForgotten = i mod 3 != 0)
    memory.write(seasonsBegunAt, uint8(game.seasonsBegun + seasons))
    result = @[]
    for turn, team in teams:
      memory.mix(turn, team)
      let choice = computer.call(chooseManagerAt, {eax: int(team)})
      result.add Note(what: game.clubs[team].englishLongName,
                      result: $cast[int16](choice and 0xFFFF) & " " & $memory.readRandom.state)

proc askAboutPast(computer: Computer): seq[tuple[expected, found: bool]] =
  ## Has a dismissed manager left two teams lately, for the original and for the port? However known
  ## he is, and however many seasons later.
  let memory = computer.memory
  let id = memory.readClub(arsenal).manager.get
  computer.noteDismissal(arsenal)
  let now = memory.readGame.seasonsBegun
  result = @[]
  for reputation in countup(0, 200, 25):
    var manager = memory.readManager(id)
    manager.reputation = reputation
    memory.writeManager(id, manager)
    for season in now .. now + 32:
      memory.write(seasonsBegunAt, uint8(season))
      for team in [arsenal, chelsea]:
        let hasLeft = computer.call(hasLeftAt, {eax: int(team), edx: int(id)}) and 0xFF
        result.add (hasLeft != 0, computer.readCareer(id).hasLeftLately(team, reputation, season))

proc askAboutPast(state: string): seq[tuple[expected, found: bool]] =
  let player = restoreFrom(state, originalOnly)
  let answers = new typeof(result)
  player.perform(proc () = answers[] = player.computer.askAboutPast)
  player.close
  answers[]

suite "the choice of a manager":
  test "depends on how long a team remembers who has left it":
    let answers = askAboutPast(seasonFolder / "1998-02")
    for (expected, found) in answers: check found == expected
    let hasFound = (true, true) in answers
    check hasFound

  test "is the original's for clubs and countries of all kinds":
    for (seasons, month) in cases:
      let pair = newPair(seasonFolder / month, vary)
      pair.original.computer.onReaching(beginsChoice, proc (computer: Computer) =
        computer.memory.write(computer.processor[esp] + luckAt, 0'u16))
      pair.doBoth(chooseForMany(seasons))
      pair.close
