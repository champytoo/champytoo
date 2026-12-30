## What boards think and say, and what a career leaves behind, by ChampyToo's rules against the
## original's.

import std/[options, os, random]
import helpers/[pairs, player, prepared_teams, states, suites, walks]
import host/[addresses, club_bridges, computer, live_game, processor]
import original_saves/[game_reader, original_memory]
import sim/bugs
import sim/managers/boards
from io/club_layouts import mostSeasons
import sim/transfers/transfers
import sim/teams except Player
import sim/games except Player
import world/worlds except Player

# --- Boards ---
# What boards think of managers, and how managers come and go, by ChampyToo's rules against the
# original's.

const
  lastTicketsAt = 0x223'u32 ## the first amount of the last month, in the record of a club
  rules = [securityAt, demandsAt]
  person = HumanId(0)
  months = ["1997-08", "1998-01", "1998-05"]
  moods = [0, 1200, 2499, 2500, 3000, 3001, 3499, 4999, 5000, 6499, 6999, 7000, 7499, 8499, 8500,
           10000]
  budgets = [-9e6, -50_001.0, -50_000, 0, 2.5e6, 4.9e6, 5e6, 9.9e6, 1e7, 1.9e7, 2e7]

proc upset(memory: OriginalMemory) =
  ## Give each team another mood, and its manager another past.
  let game = memory.readGame
  for id, club in game.clubs:
    var other = club
    let number = int(id)
    other.confidence = number * 37 mod 9000 + 1
    other.pastConfidence = if number mod 3 == 0: number * 53 mod 9000 else: 0
    other.trust = 5000 + number * 11 mod 5000
    other.matchesToProve = number mod 90
    other.monthsInCharge = number * 7 mod 121
    other.cash = float(number mod 40) * 1.5e6 - 1e6
    memory.writeClub(id, other)
    if number mod 4 == 0: memory.noteAnswer(person, id, applied)

proc judgeAll(computer: Computer): seq[Note] =
  let game = computer.memory.readGame
  result = @[]
  for id, club in game.clubs:
    if club.manager.isNone: continue
    for rule in rules:
      result.add Note(what: club.englishLongName & rule.toListed.repr,
                      result: $(computer.call(rule, {eax: int(id)}) and 0xFFFF))

proc exchangeManagers(computer: Computer): seq[Note] =
  ## Let managers of many teams, clubs and countries, change places.
  const every = 3
  let game = computer.memory.readGame
  var last = none(tuple[team: ClubId, manager: ManagerId, isNational: bool])
  result = @[]
  for id, club in game.clubs:
    if club.manager.isNone or int(id) mod every != 0: continue
    computer.call(dismissAt, {eax: int(id)})
    if last.isSome and last.get.isNational == club.isNational:
      computer.call(engageAt, {eax: int(last.get.team), edx: int(club.manager.get)})
    last = some((id, club.manager.get, club.isNational))

proc tellAll(prepare: proc (memory: OriginalMemory; turn: int); team: proc (game: Game): ClubId;
             count: int) =
  ## Compare the page that a board shows, for many opinions.
  var pair = newPair(mainMenu, leadCountry)
  pair.ignoresAnswers = true
  let id = pair.original.computer.memory.readGame.team
  for turn in 0 ..< count:
    for player in [pair.original, pair.ours]: prepare(player.computer.memory, turn)
    pair.begin(tellOpinionAt, {eax: int(id)}, "opinion " & $turn)
    pair.press(doneControl, "after opinion " & $turn)
  pair.close

suite "the boards of clubs and countries":
  test "are as content as in the original, and want as much":
    for month in months:
      let pair = newPair(seasonFolder / month, upset)
      pair.doBoth(judgeAll)
      pair.close

  test "are never content with a country's manager who has too many matches left to prove himself":
    let pair = newPair(seasonFolder / "1998-05", upset)
    let computer = pair.original.computer
    let game = computer.memory.readGame
    var overflows = 0
    for id, club in game.clubs:
      if club.manager.isNone: continue
      let security = int(cast[int16](computer.call(rules[0], {eax: int(id)}) and 0xFFFF))
      check game.security(id, {overflowingTrust}) == security
      if security < 0: inc overflows
    check overflows > 0
    pair.close

  test "take managers on and dismiss them as in the original":
    for state in [mainMenu.makePath, seasonFolder / "1998-01", seasonFolder / "1998-05"]:
      let pair = newPair(state, upset) # nobody plays in the recorded season
      pair.doBoth(exchangeManagers)
      pair.compareEverything

  test "say what they think of a club's manager and of its money":
    tellAll(proc (memory: OriginalMemory; turn: int) =
              var club = memory.readClub(arsenal)
              club.confidence = moods[turn mod moods.len]
              (club.pastConfidence, club.trust) = (0, 0)
              club.cash = budgets[turn mod budgets.len]
              memory.writeClub(arsenal, club)
              var manager = memory.readManager(club.manager.get)
              manager.reputation = turn # a better known one is always liked
              memory.writeManager(club.manager.get, manager)
              memory.write(arsenal.placeOf.address + lastTicketsAt, float64(turn mod 3 - 1) * 1e6),
            proc (game: Game): ClubId = arsenal, 24)

  test "say what they think of a country's manager":
    tellAll(proc (memory: OriginalMemory; turn: int) =
              let id = memory.readGame.findCountry
              var country = memory.readClub(id)
              country.confidence = moods[turn]
              (country.pastConfidence, country.trust) = (0, 0)
              memory.writeClub(id, country),
            findCountry, moods.len)

# --- What boards say ---
# What a board tells its manager, by ChampyToo's rules against the original's.

type Comment = tuple[listing: Address, number: int, words: string, rest: seq[int]]
  ## A routine that comments something, and what it is told.

const wordsAt = 0x3000'u32 ## for a text that is handed over

proc isTold(player: Player; team: ClubId; comment: Comment) =
  let answer = new Answer
  player.answer = answer
  player.perform(proc () =
    player.computer.memory.writeBytes(wordsAt, comment.words & "\0")
    answer[] = some(player.computer.call(comment.listing, {
      eax: int(team), edx: comment.number, ebx: int(wordsAt)}, comment.rest)))

proc compare(comments: seq[Comment]; teams: seq[ClubId]): int =
  ## Let boards comment all of that. Returns how many comments there were to read.
  var pair = newPair(mainMenu, leadCountry)
  pair.ignoresAnswers = true
  result = 0
  for i in 0 ..< comments.len * teams.len:
    let (comment, team) = (comments[i div teams.len], teams[i mod teams.len])
    let where = $comment
    if pair.act(where, proc (player: Player) = player.isTold(team, comment)).isNone:
      inc result
      pair.press(doneControl, where)
  pair.compareEverything(pointerScratch & @[(wordsAt.toListed, 100)])

suite "what boards say":
  let england = restore(mainMenu).computer.memory.readGame.findCountry
  let teams = @[arsenal, england, chelsea] # a person leads the first two

  test "is as in the original about results and events":
    var comments: seq[Comment]
    for change in [-601, -600, -401, -400, -201, -200, 0, 199, 200, 399, 400, 599, 600]:
      comments.add (resultAt, change, "3-1 win over Leeds", @[])
    for change in [-2501, -2500, -1001, -1000, -501, -500, 499, 500, 999, 1000, 2499, 2500]:
      comments.add (eventAt, change, "winning the League", @[])
    check comments.compare(teams) == 2 * (10 + 10)

  test "is as in the original about the table":
    var comments: seq[Comment]
    for confidence in [2499, 2500, 3499, 3500, 4499, 4500, 5499, 5500, 6499, 6500, 7499, 7500, 8499,
                       8500]:
      comments.add (positionAt, confidence, "", @[])
    check comments.compare(@[arsenal, chelsea]) == 12

  test "is as in the original about money, seats and retiring":
    var comments: seq[Comment] = @[(retirementAt, 0, "", @[])]
    for amount in [2000.0, 250_000, 1_200_000]: # as the original has rounded them before
      comments.add (giftAt, 0, "", @(amount.halves))
      comments.add (newSeatsAt, 0, "", @(amount.halves) & @[1200, 40_500])
    check comments.compare(@[arsenal, chelsea]) == 2 + 6

# --- Careers of players ---
# How ChampyToo writes down the season of a player, against the original's way.

const
  careerSize = mostSeasons * seasonSize
  thisYear = 97'u8
  playerStep = 13

proc makeUpSeason(memory: OriginalMemory; random: var Rand; number: int; club: ClubId) =
  ## Let one of the latest seasons in memory be one of this year, for a club.
  let start = careerAt + uint32(number * seasonSize)
  memory.write(start, thisYear)
  memory.write(start + 1, int16(club))
  let isArrival = random.rand(1)
  memory.write(start + 3, uint8(isArrival))
  memory.write(start + 4, uint8(isArrival * random.rand(ord(high(TransferKind)))))
  for offset in [15'u32, 16, 17, 18, 20, 21, 22, 23]:
    memory.write(start + offset, uint8(random.rand(3)))

proc putOnLoan(memory: OriginalMemory; id: PlayerId; club: ClubId) =
  var player = memory.readPlayer(id)
  player.isOnLoan = true
  player.loanClub = some(club)
  memory.writePlayer(id, player)

proc noteSeasons(computer: Computer): seq[Note] =
  ## Every so many players, some of them on loan, some with other clubs this year, and some who have
  ## just come.
  let memory = computer.memory
  let game = memory.readGame
  var random = initRand(3)
  result = @[]
  for id, player in game.players:
    if int(id) mod playerStep != 0: continue
    computer.call(loadCareerAt, {eax: memory.readSlot, edx: int(id)})
    let clubs = [player.club.get, ClubId(600), ClubId(601)]
    let isLent = player.isOnLoan or random.rand(2) == 0
    if isLent: memory.putOnLoan(id, random.sample(clubs[1 .. 2]))
    for number in 0 ..< random.rand(3): memory.makeUpSeason(random, number, random.sample(clubs))
    let isArrival = if isLent: 0 else: random.rand(1) # who comes on loan comes for nothing
    let fee = cast[array[2, int32]](float(isArrival * random.rand(1_000_000)))
    computer.call(noteSeasonAt, {eax: int(id), edx: isArrival,
                               ebx: isArrival * random.rand(ord(high(TransferKind)))},
                  int(fee[0]), int(fee[1]), isArrival * random.rand(1), isArrival * random.rand(1))
    result.add Note(what: "the season of player " & $id,
                    result: memory.readBytes(careerAt, careerSize))

suite "careers":
  test "get this season as in the original":
    for state in [mainMenu.makePath, seasonState]:
      if not fileExists(state): continue
      let pair = newPair(state)
      pair.doBoth(noteSeasons)
      pair.compareEverything
