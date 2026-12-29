## Teams and players that tests need: some that people lead, and some to whom much happens.

import std/[options, os, random]
import states
import ../host/[addresses, live_game]
import original_saves/original_memory
import sim/[games, lists, teams]
import sim/players/injuries
import sim/teams/squads

# --- Countries ---
# A person who leads England, for the tests of national squads.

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

# --- Fixture walks ---
# Teams of a snapshot, and people who lead them.

const
  arsenalName* = "Arsenal"

func findTeam*(game: Game; name: string): ClubId =
  for id, club in game.clubs:
    if club.englishShortName == name: return id
  raise newException(KeyError, "there is no such team")

proc employ*(memory: OriginalMemory; clubs: varargs[string]) =
  ## Let people play as the managers of these clubs.
  let game = memory.readGame
  for i, club in clubs:
    let id = game.clubs[game.findTeam(club)].manager.get
    var manager = game.managers[id]
    manager.human = some(HumanId(i))
    memory.writeManager(id, manager)
    if i >= game.humans.len: # there were not so many before
      memory.writeHuman(HumanId(i), Human(manager: id))
      memory.write(humanCountAt, uint8(i + 1))

# --- Eventful days ---
# Players to whom much happens, for the tests of their days.

const
  weekdays = 0x8BC5D0'u32.listed ## of each date
  daysPerMonth* = 28
  (cupBarsAt, cupCount) = (0x8D, 50) ## of a player: whether each competition lets him play
  tooLateForGroups = 3'u8
  managersAt = 0x1EFDB0'u32.listed + 0x17 ## where it says which person each is
  managerSize = 0x27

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
  player.callUp = notCalledUp.after(random.rand(3))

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
  player.transferStatus = undecided.after(random.rand(5))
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
  player.loanUse = unused.after(random.rand(3))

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

proc barFromCups*(memory: OriginalMemory; id: PlayerId) =
  ## Let a player have come too late for all competitions of this season.
  const tooLateForSeason = 4'u8
  for cup in 0 ..< cupCount:
    memory.write(playersAt + uint32(int(id) * playerSize + cupBarsAt + cup), tooLateForSeason)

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
  let place = weekdays + uint32(day * 13 + int(memory.read(todaysMonthAt, uint8)))
  memory.write(todaysDayAt, uint8(day))
  memory.write(weekdayAt, memory.read(place, uint8))

proc findState*(month: string): string =
  ## The snapshot of a month, or if no season was recorded, of a day on which a match is.
  let path = seasonFolder / month
  if fileExists(path): path else: matchDay.makePath
