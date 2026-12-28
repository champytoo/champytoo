## Days in the life of players to whom much happens, by the port's rules and the original's.

import std/[options, os, random]
import host/[computer, day_pause, live_game, processor]
import original_saves/[addresses, original_memory]
import sim/[games, injuries, teams]
import forgotten, pairs, states, suites
import player except Player

const
  passDays* = 0x62984'u32
  messagePage = 0x7972C'u32
  emptyText = 0xE9F80'u32.listed
  dayAt = 0xA4496C'u32.listed
  monthAt = 0xA4496E'u32.listed
  weekdayAt = 0xA44970'u32.listed
  weekdays = 0x8BC5D0'u32.listed ## of each date
  playersAt = 0x1F3DE0'u32.listed
  playerSize = 0x168
  daysPerMonth* = 28
  readOn = 99 ## the control of a page of news
  mostPages = 500
  (cupBarsAt, cupCount) = (0x8D, 50) ## of a player: whether each competition lets him play
  tooLateForGroups = 3'u8
  managersAt = 0x1EFDB0'u32.listed + 0x17 ## where it says which person each is
  managerSize = 0x27
  humanCountAt = 0xA4495A'u32.listed

proc drawDate(random: var Rand; today: Date): Date =
  ## Mostly today, or else a day of this month and any year near it.
  result = today
  if random.rand(1) == 0: return
  result.day = random.rand(1 .. daysPerMonth)
  result.month = random.rand(max(1, today.month - 1) .. min(12, today.month + 2))
  result.year = today.year + random.rand(-1 .. 1)

proc varyHealth(player: var Player; random: var Rand) =
  ## Many are hurt or ill, some of them for good, and many will hurt themselves.
  player.fitness = random.rand(60 .. 100)
  player.condition = random.rand(8000 .. 10000)
  player.attributes[injuryProneness] = random.rand(1 .. 100)
  player.nationalSeason.games = random.rand(3)
  if random.rand(5) > 0: return
  let last = if random.rand(1) == 0: foodPoisoning else: high(Injury)
  player.injury = random.rand(cold .. last)
  player.daysInjured = if random.rand(9) == 0: random.rand(8 .. 600) else: random.rand(1 .. 4)
  player.isInjuryKnown = random.rand(6) > 0
  player.isHurtInMatch = random.rand(1) == 0
  player.endsCareer = random.rand(4) == 0
  player.attributes[determination] = random.rand(1 .. 20)
  if random.rand(1) == 0: return
  player.reputation = random.rand(150 .. 200) # so that others hear of it
  if random.rand(1) == 0: (player.daysInjured, player.isInjuryKnown) = (600, false)
  player.nationalSeason.games = random.rand(1)
  player.callUp = CallUp(random.rand(3))

proc varyBans(player: var Player; random: var Rand; today: Date) =
  for kind, ban in player.bans.mpairs:
    ban.isOver = random.rand(9) == 0
    if random.rand(3) > 0: continue
    ban.latest = random.rand(1 .. 4)
    ban.matches = ban.latest + random.rand(1) * random.rand(3)
    ban.isForPoints = random.rand(1) == 0
    ban.isForRedCard = random.rand(3) > 0 or not ban.isForPoints
    ban.isAnnounced = random.rand(1) == 0
    if kind == domesticBan: ban.start = some(random.drawDate(today))
  player.domesticSeason.discipline = random.rand(50)

proc varyContract(player: var Player; random: var Rand; game: Game) =
  ## Many are here for long and not happy, and think about it on one of the next days.
  const (thinkingDays, daysTested) = (30, 6)
  let today = game.today.get
  player.settled = random.rand(-100 .. 100)
  player.transferStatus = TransferStatus(random.rand(5))
  player.suitors = random.rand(2)
  player.isPriceFixed = random.rand(1) == 0
  player.hasWorkPermit = random.rand(4) > 0
  player.joined = some(random.drawDate(today))
  player.contractEnds = some(random.drawDate(today))
  if random.rand(1) == 0:
    player.joined.get.year -= random.rand(1 .. 3)
    player.contractEnds.get.year += random.rand(1 .. 2)
    player.schedule = (game.daysPlayed + random.rand(daysTested)) mod thinkingDays
  for clause in ReleaseClause:
    if random.rand(2) == 0: player.clauses.incl clause else: player.clauses.excl clause
  player.dueClauses = {}
  for clause in player.clauses * {relegationRelease, nonPromotionRelease}:
    if random.rand(3) == 0: player.dueClauses.incl clause
  player.isContractOver = random.rand(4) == 0
  player.daysOutOfContract = random.rand(28)
  if random.rand(1) > 0: return
  player.offer = some(Contract(wage: player.wage * random.rand(0.5 .. 2.5), bonuses: {winBonus},
    ends: some(Date(day: 1, month: 6, year: today.year + random.rand(1 .. 5)))))

proc varyLoan(player: var Player; random: var Rand; clubs: seq[ClubId]) =
  player.daysAfterLoan = random.rand(30)
  if random.rand(3) > 0: return
  player.loanClub = some(random.sample(clubs))
  player.isOnLoan = player.loanClub != player.club
  player.loanUse = LoanUse(random.rand(3))

proc varyPlayers*(memory: OriginalMemory) =
  ## Many players have something to get over, and nothing else.
  var random = initRand(21)
  for id, original in memory.readGame.players:
    var player = original
    player.varyHealth(random)
    memory.writePlayer(id, player)

proc letPeopleLead*(memory: OriginalMemory; game: Game; random: var Rand): seq[ClubId] =
  ## Choose some teams, and let people lead most of these.
  result = @[]
  for id, club in game.clubs:
    if club.manager.isNone or not (game.isPlayed(id) or club.isNational): continue
    if random.rand(9) > 0: continue
    result.add id
    if random.rand(2) > 0: memory.write(managersAt + managerSize * uint32(club.manager.get), 0'u8)
  if game.humans.len == 0: memory.write(humanCountAt, 1'u8) # nobody plays in the season

proc varyAll*(memory: OriginalMemory) =
  ## Let people lead some clubs and countries, whose players have all that a day can bring. Of the
  ## others, only some are not as before.
  var random = initRand(33)
  let game = memory.readGame
  let clubs = memory.letPeopleLead(game, random)
  for id, original in game.players:
    var player = original
    if random.rand(9) == 0: player.varyHealth(random)
    if player.club.get in clubs or random.rand(20) == 0:
      player.varyBans(random, game.today.get)
      player.varyContract(random, game)
      player.varyLoan(random, clubs)
    memory.writePlayer(id, player)
    for cup in 0 ..< cupCount:
      let place = playersAt + uint32(int(id) * playerSize + cupBarsAt + cup)
      if random.rand(9) == 0: memory.write(place, tooLateForGroups)

proc setDay*(memory: OriginalMemory; day: int) =
  ## Go to another day of the same month.
  let place = weekdays + uint32(day * 13 + int(memory.read(monthAt, uint8)))
  memory.write(dayAt, uint8(day))
  memory.write(weekdayAt, memory.read(place, uint8))

proc settlePrice(pair: Pair; place: Address) =
  ## The original computes with more digits, so now and then what a player is worth falls on the
  ## other side of a round number. Take that over from it.
  const (priceAt, mostChange) = (0x7A'u32, 0.01)
  let expected = pair.original.computer.memory.read(place + priceAt, float64)
  let memory = pair.port.computer.memory
  if abs(memory.read(place + priceAt, float64) - expected) < mostChange * expected:
    memory.write(place + priceAt, expected)

proc comparePlayers*(pair: Pair; where: string) =
  ## In the end most of them are as fit as can be, whatever happened before, so do it each day.
  for number in 0 ..< pair.port.computer.memory.countPlayers:
    let place = playersAt + uint32(number * playerSize)
    if pair.isSame(place, playerSize): continue
    pair.settlePrice(place)
    if not pair.isSame(place, playerSize):
      raise newException(Mismatch, where & ": player " & $number & " is another")

func isAsked*(pair: Pair): bool =
  ## Is the page that is open a question?
  let pause = pair.port.computer.memory.readPause
  pause.isSome and pause.get.isQuestion

func chooseControl*(pair: Pair; pages: int): int = (if pair.isAsked: pages mod 2 else: readOn)
  ## Read on, or answer a question in turn with no and yes.

proc passDay(pair: Pair; where: string) =
  ## With all the news that it brings.
  var answer = pair.begin(passDays, noRegisters, where)
  var pages = 0
  while answer.isNone and pages < mostPages:
    inc pages
    answer = pair.press(pair.chooseControl(pages), where & ", page " & $pages)
  check answer.isSome
  pair.comparePlayers(where)

proc newDayPair*(path: string; vary: proc (memory: OriginalMemory)): Pair =
  ## Both on the day of a snapshot, with players who are changed by `vary`.
  result = newPair(path, vary)
  result.ignoresAnswers = true
  result.setForgotten

proc settleMouse*(pair: Pair) =
  ## The arrow of the mouse only moves on while the program runs, which the original does for longer
  ## after the last page. One more page without words lets both come to rest.
  pair.begin(messagePage, {eax: 0, edx: int(emptyText), ebx: int(emptyText), ecx: 1}, "at the end")
  pair.press(readOn, "at the end")

proc compareDays*(path: string; days: Slice[int]; vary: proc (memory: OriginalMemory)) =
  ## Let some days of a month go by, with all their news, and compare all memory.
  let pair = newDayPair(path, vary)
  for day in days:
    for player in [pair.original, pair.port]: player.computer.memory.setDay(day)
    pair.passDay("day " & $day)
  pair.settleMouse
  pair.compareEverything

proc findState*(month: string): string =
  ## The snapshot of a month, or if no season was recorded, of a day on which a match is.
  let path = seasonFolder / month
  if fileExists(path): path else: matchDay.makePath
