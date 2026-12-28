## The port's page of a player against the original's.

import std/[options, os, random, sequtils]
import host/[computer, live_game, processor]
import original_saves/[addresses, original_memory]
import sim/[careers, games, injuries, positions, squads, teams]
import ui/[page, player, player_skills, wording]
import pairs, player, states, suites

const
  showPlayer = 0x5EC60'u32
  describePlaces = 0x66F84'u32
  describeAbsenceAt = 0x35E84'u32
  nobodyLeavesAt = 0xA44965'u32.listed ## or pages without a manager close by themselves
  topicCount = ord(high(PlayerTopic)) + 1
  arsenal = ClubId(592)
  england = ClubId(755)
  seasonState = seasonFolder / "1998-02"
  step = 307 ## how many players are left out after each
  mostTerms = 9 ## that a contract has room for on the page
  absences = [1, 2, 3, 5, 6, 9, 10, 20, 21, 25, 26, 40, 41, 55, 56, 75, 76, 284, 286, 400, 700]
  longestAbsence = 800
  lostAbsence = 285 ## the original forgot this number, and says whatever it said last
  mostSteps = 30
  fillSquad = 0x65DB0'u32 ## makes up players for a team that has too few
  enoughPlayers = 14
  dealingAt = 0xA4495D'u32.listed ## whether a page of a deal is open
  oneSeason = CareerSeason(year: 1997, club: some(arsenal))

proc prepare(memory: OriginalMemory) = memory.write(nobodyLeavesAt, 1'u8)

proc makeUpHealth(random: var Rand; player: var games.Player; today: Date) =
  if random.rand(2) == 0:
    player.daysInjured = random.sample(absences)
    player.injury = random.rand(cold .. fracturedSkull)
    player.isInjuryKnown = random.rand(2) > 0
  for ban in player.bans.mitems:
    ban.matches = max(0, random.rand(-3 .. 12))
    let start = Date(year: today.year, month: random.rand(1 .. 12), day: random.rand(1 .. 28))
    ban.start = [none(Date), some(today), some(start)][random.rand(2)]
  player.condition = random.rand(10000)
  player.form = random.rand(50 .. 80)
  player.morale = random.rand(20)

proc makeUpContract(random: var Rand; player: var games.Player) =
  for bonus in Bonus:
    if random.rand(2) == 0: player.bonuses.incl bonus
  for clause in ReleaseClause:
    if random.rand(2) == 0 and player.bonuses.card + player.clauses.card < mostTerms:
      player.clauses.incl clause
  player.isContractOver = random.rand(3) == 0
  player.hasWorkPermit = random.rand(3) > 0
  player.transferStatus = random.rand(TransferStatus)
  if random.rand(5) == 0: player.wage = 0
  if random.rand(5) == 0: player.contractEnds = none(Date)

proc makeUpRecord(random: var Rand; record: var PlayingRecord) =
  if random.rand(3) == 0: return
  record = PlayingRecord(games: random.rand(1 .. 40), goals: random.rand(9),
                         assists: random.rand(9), ratingSum: random.rand(200),
                         bestMan: random.rand(5), yellowCards: random.rand(9),
                         redCards: random.rand(3))

proc makeUpPlayers(memory: OriginalMemory) =
  ## Let there be players with everything that the page can say of one.
  memory.prepare
  let game = memory.readGame
  var random = initRand(7)
  for id, player in game.players:
    if int(id) mod step != 0: continue
    var player = player
    random.makeUpHealth(player, game.today.get)
    random.makeUpContract(player)
    for record in [addr player.domesticSeason, addr player.europeanSeason,
                   addr player.nationalSeason]: random.makeUpRecord(record[])
    player.domesticSeason.discipline = random.rand(40)
    player.isOnLoan = random.rand(4) == 0
    if player.isOnLoan: player.loanClub = some([arsenal, ClubId(600)][random.rand(1)])
    player.callUp = random.rand(CallUp)
    player.caps = max(0, random.rand(-3 .. 3))
    for fit in player.positions.mitems: fit = random.rand(Fit)
    player.positions[goalkeeper] = [Fit(0), 0, 0, ownPlace][random.rand(3)] # nobody is half of one
    for fit in player.sides.mitems: fit = random.rand(Fit)
    # Everybody has a place and a side of his own, or the original writes what it wrote before.
    player.positions[random.rand(defender .. attacker)] = ownPlace
    player.sides[random.rand(Side)] = ownPlace
    memory.writePlayer(id, player)

proc newPlayerPair(snapshot: string; prepare: proc (memory: OriginalMemory)): Pair =
  result = newPair(snapshot, prepare)
  result.ignoresAnswers = true

proc checkCareer(pair: Pair; where: string) =
  ## Turn the pages, further than there are.
  for turn in [previousTarget, nextTarget, nextTarget, nextTarget, previousTarget]:
    pair.press(turn, where & ", turning by " & $turn)

proc checkPlayer(pair: Pair; id: PlayerId; where = "") =
  ## All parts of his page.
  let where = where & "player " & $id
  require pair.begin(showPlayer, {eax: int(id)}, where).isNone
  for topic in 1 .. topicCount:
    let number = topic mod topicCount
    if not pair.original.has(number): continue
    pair.press(number, where & ", topic " & $number)
    pair.press(number, where & ", the same again")
    if number == ord(careerTopic): pair.checkCareer(where)
  require pair.press(doneControl, where).isSome

proc checkPlayers(snapshot: string; prepare: proc (memory: OriginalMemory)) =
  let pair = newPlayerPair(snapshot, prepare)
  let count = pair.original.computer.memory.readGame.players.len
  for id in countup(0, count - 1, step): pair.checkPlayer(PlayerId(id))
  pair.compareEverything

func smallTeam(game: Game): ClubId =
  ## A club with few players.
  for id, club in game.clubs:
    if club.squadSize in 1 ..< enoughPlayers and not game.isNational(id) and game.isReal(id):
      return id
  raise newException(KeyError, "there is no such club")

proc fillSmallTeam(computer: Computer): seq[Note] =
  computer.call(fillSquad, {eax: int(computer.memory.readGame.smallTeam), edx: 0})
  @[]

proc checkMadeUpPlayer(pair: Pair) =
  ## Somebody who only plays because his team has too few.
  pair.doBoth(fillSmallTeam)
  let game = pair.original.computer.memory.readGame
  var madeUp: seq[PlayerId]
  for club in game.clubs.items:
    for player in club.squadPlayers:
      if int(player) >= game.players.len: madeUp.add player
  require madeUp.len > 0
  pair.checkPlayer(madeUp[^1], "made up, ")
  pair.compareEverything

proc followAction(pair: Pair; number: int; where: string) =
  ## Go where a button leads, and leave all pages after it.
  pair.press(number, where)
  var steps = 0
  while not pair.original.has(ord(careerTopic)):
    inc steps
    require steps < mostSteps
    let back = if pair.original.has(doneControl): doneControl
               else: pair.original.controlNumbers[^1]
    pair.press(back, where & ", back by " & $back)

proc leadEngland(memory: OriginalMemory) =
  ## Let the manager of Arsenal have England too.
  memory.prepare
  var team = memory.readClub(england)
  team.manager = memory.readClub(arsenal).manager
  memory.writeClub(england, team)

proc checkActions(snapshot: string) =
  ## What a person can do with his own players, those of others, and those of his country.
  let pair = newPlayerPair(snapshot, leadEngland)
  let game = pair.original.computer.memory.readGame
  let ours = game.clubs[arsenal].squad[3].get
  let capped = game.clubs[england].squad[0].get
  for id in [ours, capped, PlayerId(1000)]:
    pair.begin(showPlayer, {eax: int(id)}, "player " & $id)
    for number in ord(manage) .. ord(callUp):
      if pair.original.has(number): pair.followAction(number, $id & ", action " & $number)
    pair.press(doneControl, "leaving")
  pair.compareEverything

proc listWrongTexts(): seq[string] =
  ## For which times and players the port has other words than the original.
  let player = restoreFrom(mainMenu.makePath, originalOnly)
  let memory = player.computer.memory
  memory.makeUpPlayers
  let wrong = new seq[string]
  player.perform(proc () =
    proc ask(routine: Address; number: int): string =
      let text = player.computer.call(routine, {eax: number, edx: 0, ebx: 0})
      memory.readText(cast[Address](text))
    for days in 1 .. longestAbsence:
      if days != lostAbsence and ask(describeAbsenceAt, days) != describeAbsence(days):
        wrong[].add $days & " days"
    for id, someone in memory.readGame.players:
      let text = ask(describePlaces, int(id))
      if text != someone.spellPositions: wrong[].add text & " for player " & $id)
  wrong[]

proc checkDuringDeal(pair: Pair) =
  ## While a deal is made about somebody, no other can begin.
  let team = pair.original.computer.memory.readClub(arsenal)
  for id in [team.squad[3].get, PlayerId(1000)]: pair.checkPlayer(id, "in a deal, ")
  pair.compareEverything

suite "the page of a player":
  test "is the original's on the first day":
    checkPlayers(mainMenu.makePath, prepare)

  test "is the original's for players with everything that can be said":
    checkPlayers(mainMenu.makePath, makeUpPlayers)

  test "is the original's in the middle of a season":
    if fileExists(seasonState): checkPlayers(seasonState, prepare) else: skip()

  test "is the original's before and in a match":
    for state in [matchDay, inMatch]:
      let pair = newPlayerPair(state.makePath, prepare)
      let game = pair.original.computer.memory.readGame
      let team = game.clubs[arsenal]
      for member in team.squad[0 .. 2] & game.clubs[england].squad[0 .. 2]:
        pair.checkPlayer(member.get, $state & ", ")
      pair.compareEverything

  test "is the original's for a player who is made up":
    checkMadeUpPlayer(newPlayerPair(mainMenu.makePath, prepare))

  test "leads to what the original's does":
    checkActions(mainMenu.makePath)

  test "is the original's while a deal is made":
    checkDuringDeal(newPlayerPair(mainMenu.makePath, proc (memory: OriginalMemory) =
      memory.leadEngland
      memory.write(dealingAt, 1'u8)))

  test "names the places and the time out as the original does":
    check listWrongTexts() == newSeq[string]()

suite "bugs of the page of a player":
  test "a career that fills its page has no empty one after it":
    func count(seasons: int; hasEmptyPage: bool): int =
      CareerView(career: repeat(oneSeason, seasons), hasEmptyPage: hasEmptyPage).pageCount
    check [count(0, false), count(12, false), count(13, false), count(24, false)] == [1, 1, 2, 2]
    check [count(0, true), count(11, true), count(12, true), count(24, true)] == [1, 1, 2, 3]

  test "the worst form and morale have names":
    let page = newPage(default(Lettering))
    for hidesWorstMood in [false, true]:
      var shown = page
      shown.addPlayerSkills(games.Player(), age = 20, hidesWorstMood)
      for mood in ["Very Poor", "Very Low"]:
        check shown.strokes.anyIt(it.kind == textStroke and it.text == mood) != hidesWorstMood
