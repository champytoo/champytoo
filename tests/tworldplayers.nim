## The life of the players of a world, and the pages about them, against the original's.

import std/[options, os, random, sequtils]
import helpers/[known_runs, pairs, player, prepared_teams, states, suites, visits, walks,
                world_days]
import host/[addresses, computer, live_competitions, live_game, player_bridges, processor]
import original_saves/original_memory
import play/doors
import play/countries/associations
import play/days/[everybody, player_days]
import play/teams/[opened_pages, team_pages]
import sim/[games, teams]
import sim/competitions/fixtures
import sim/players/injuries
import sim/teams/formations
import ui/[names, player, wording]
import world/guests
from sim/bugs import pageBugs

# --- The life of players ---
# The life of the players of a world, against that in the original.

const
  beforeQualifiers = Date(year: 1997, month: 8, day: 10)
  dayBeforeMatches = 19

proc newPlayerDays(path: string; vary: proc (memory: OriginalMemory)): tuple[days: WorldDays;
                                                                           people: People] =
  let days = newWorldDays(path, vary)
  (days, newPeople(days.world, days.display, pageBugs))

proc compareDay(days: WorldDays; people: People; day: int): int {.discardable.} =
  ## Returns how many pages there were.
  days.goTo(day)
  days.compareStep("day " & $day, passPlayerDayAt, proc () = people.letPlayersLive(newDoors()))

proc lookAtAskers(pages: Pair): tuple[pages, askers: int] =
  ## Whoever is asked about a player looks at his page before the answer. All else is only read.
  const (no, yes, factfile) = (0, 1, 2)
  result = (0, 0)
  while pages.original.answer[].isNone:
    inc result.pages
    if pages.original.has(yes) and pages.original.has(factfile):
      inc result.askers
      pages.press(factfile, "the page of who asks")
      pages.press(doneControl, "back to the question")
    pages.press((if pages.original.has(doneControl): doneControl
                 elif result.askers mod 2 == 0: no
                 else: yes), "the answer")

proc openPlayersFrom(doors: Doors; teamPages: TeamPages) =
  doors.openPlayer = proc (player: PlayerId) = teamPages.showPlayer(player)

proc compareWishes(days: WorldDays; people: People; day: int) =
  ## A day on which some players ask to leave.
  let doors = newDoors()
  let teamPages = days.world.newTeamPages(days.display, doors, pageBugs)
  doors.openPlayersFrom(teamPages)
  days.openBy(doors)
  days.goTo(day)
  var seen: tuple[pages, askers: int]
  days.compareWalk("day " & $day, passPlayerDayAt, proc () = people.letPlayersLive(doors),
                   proc (pages: Pair) = seen = pages.lookAtAskers)
  check seen.pages > 10 and seen.askers > 1

proc arrangeFriendly(memory: OriginalMemory) =
  ## Let two clubs play each other before the season. That does not count as its beginning.
  memory.addFixture(Fixture(date: Date(year: 1997, month: 7, day: 20), teams: [arsenal, chelsea],
                            competition: memory.readGame.friendlies[0], ground: arsenal))

proc hurtCalledUp(memory: OriginalMemory) =
  ## Let many who are called up be hurt, which nobody knows yet.
  for id, player in memory.readGame.players:
    if player.callUp notin {inNationalTeam, inUnder21Team} or int(id) mod 3 > 0: continue
    var hurt = player
    (hurt.injury, hurt.daysInjured, hurt.isInjuryKnown) = (high(Injury), 200, false)
    hurt.reputation = 190 # so that others hear of it
    memory.writePlayer(id, hurt)

proc varyPermits(memory: OriginalMemory) =
  ## Let it be a year since many came, who are more or less settled.
  let joined = Date(year: 1997, month: 1, day: 15)
  for id, player in memory.readGame.players:
    if int(id) mod 3 > 0: continue
    var other = player
    other.joined = some(joined)
    other.settled = 60 + int(id) div 3 mod 10
    memory.writePlayer(id, other)

proc giveColds(memory: OriginalMemory) =
  ## Let all who are called up be ill, so that others can catch it where they are.
  for id, player in memory.readGame.players:
    if player.callUp notin {inNationalTeam, inUnder21Team}: continue
    var ill = player
    (ill.injury, ill.daysInjured, ill.isInjuryKnown) = (cold, 5, true)
    memory.writePlayer(id, ill)

proc compareSquads(days: WorldDays; people: People) =
  days.compareStep("the squads", nameSquadsAt, proc () = people.letCountriesNameSquads)

proc compareIll() =
  ## Let a day pass right after the countries have named their squads, of whom all are ill.
  let days = newWorldDays(mainMenu.makePath, proc (memory: OriginalMemory) =
    memory.setToday(beforeQualifiers))
  let people = newPeople(days.world, days.display, pageBugs)
  days.compareSquads(people)
  days.goTo(dayBeforeMatches)
  days.vary(giveColds)
  days.compareStep("the day", passPlayerDayAt, proc () = people.letPlayersLive(newDoors()))
  days.close

proc leaveFew(memory: OriginalMemory; team: ClubId) =
  ## Let a club have too few players.
  const left = 8
  var club = memory.readClub(team)
  for i in left ..< club.squadSize: club.squad[i] = none(PlayerId)
  club.squadSize = left
  for shirt in club.shirts.mitems: shirt.wearer = none(PlayerId)
  memory.writeClub(team, club)

proc compareRelease() =
  ## Let a club that had too few players release one while its page is open.
  const all = 0
  let days = newWorldDays(mainMenu.makePath, proc (memory: OriginalMemory) =
    memory.leaveFew(arsenal))
  let (world, hosted) = (days.world, days.hosted)
  let people = newPeople(world, days.display, pageBugs)
  let id = world.game.clubs[arsenal].squad[0].get
  days.compareStep("the release", proc () =
    hosted.call(fillUpAt, {eax: int(arsenal), edx: all})
    hosted.call(releaseAt, {eax: int(id), edx: int(world.game.freeTransfer.get)}),
    proc () =
      world.fillUpTeam(arsenal)
      people.onNewMarket:
        people.market.release(id, people.market.game.freeTransfer.get, people.books))
  check world.guests.len > 0
  days.close

proc checkOldReports() =
  ## A report leads to somebody who was made up for the match, even when he is gone, but not to the
  ## next one with his number.
  let days = newWorldDays(mainMenu.makePath, proc (memory: OriginalMemory) =
    for team in [arsenal, chelsea]: memory.leaveFew(team))
  let world = days.world
  let teamPages = world.newTeamPages(days.display, newDoors())
  world.fillUpTeam(arsenal)
  let guest = world.guests[0]
  world.current.match.competition = some(world.game.friendlies[0])
  world.current.match.teams[homeSide].appearances[1].wearer = some(guest.id)
  world.current.names[homeSide][1] = ReportedName(player: some(guest.id),
    firstName: guest.player.firstName, secondName: guest.player.secondName)
  template leadsTo: untyped = teamPages.readReport.names[homeSide][1].player
  check leadsTo == some(guest.id)
  world.sendGuestsAway
  check world.guests.len == 0
  check leadsTo == some(guest.id)
  world.fillUpTeam(chelsea)
  check world.guests.anyIt(it.id == guest.id)
  check leadsTo.isNone
  days.close

suite "the life of the players of a world":
  test "is that of the original in a season, and when those may play in Europe who came late":
    let (days, people) = newPlayerDays(findState("1998-01"), proc (memory: OriginalMemory) =
      memory.varyAll
      memory.varyPermits)
    check days.compareDay(people, 15) > 10
    days.compareDay(people, 16)
    days.vary(varyPlayers)
    for day in 17 .. 23: days.compareDay(people, day)
    days.close
  test "is that of the original while national teams play, and at the end of loans":
    let path = stateFolder / "seasons" / "france-italy-spain" / "1998-06"
    let (days, people) = newPlayerDays(path, varyAll)
    check days.compareDay(people, 1) > 10
    days.compareDay(people, 10)
    days.compareSquads(people)
    days.vary(hurtCalledUp)
    days.compareDay(people, 11)
    days.close
  comparedTest "is that of the original when the season begins, with all that players ask":
    let (days, people) = newPlayerDays(mainMenu.makePath, proc (memory: OriginalMemory) =
      memory.varyAll
      memory.arrangeFriendly)
    days.compareWishes(people, 16)
    days.close
  comparedTest "goes on elsewhere for one who is released while others are made up for his team":
    compareRelease()
  test "lead from old reports to those who were made up for the match":
    checkOldReports()

  test "is that of the original when somebody is ill at his country":
    compareIll()

# --- The pages of players ---
# The pages of players of a world, and what they lead to, against the original's.

const
  describePlaces = 0x66F84'u32
  longestAbsence = 800
  lostAbsence = 285 ## the original forgot this number, and says whatever it said last
  topicCount = ord(high(PlayerTopic)) + 1
  england = ClubId(755)
  seasonState = seasonFolder / "1998-02"
  step = 307 ## how many players are left out after each
  mostTerms = 9 ## that a contract has room for on the page
  absences = [1, 2, 3, 5, 6, 9, 10, 20, 21, 25, 26, 40, 41, 55, 56, 75, 76, 284, 286, 400, 700]
  enoughPlayers = 14
  dealingAt = 0xA4495D'u32.listed ## whether a page of a deal is open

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

proc turnCareer(pages: Pair; where: string) =
  ## Turn the pages, further than there are.
  for turn in [previousTarget, nextTarget, nextTarget, nextTarget, previousTarget]:
    pages.press(turn, where & ", turning by " & $turn)

proc lookAt(visit: TeamVisit; id: PlayerId) =
  ## All parts of his page.
  let where = "player " & $id
  visit.openPlayer(id, where, proc (pages: Pair) =
    for topic in 1 .. topicCount:
      let number = topic mod topicCount
      if not pages.original.has(number): continue
      pages.press(number, where & ", topic " & $number)
      pages.press(number, where & ", the same again")
      if number == ord(careerTopic): pages.turnCareer(where)
    pages.press(doneControl, where & ", done"))

proc lookAtSome(path: string; prepare: proc (memory: OriginalMemory) = nil) =
  let visit = newTeamVisit(path, prepare)
  for id in countup(0, visit.game.players.len - 1, step): visit.lookAt(PlayerId(id))
  visit.compareGames("the players")
  visit.close

func smallTeam(game: Game): ClubId =
  ## A club with few players.
  for id, club in game.clubs:
    if club.squadSize in 1 ..< enoughPlayers and not game.isNational(id) and game.isReal(id):
      return id
  raise newException(KeyError, "there is no such club")

proc lookAtMadeUp() =
  ## Somebody who only plays because his team has too few.
  let visit = newTeamVisit(mainMenu)
  visit.fillUp(visit.game.smallTeam)
  visit.lookAt(visit.world.guests[^1].id)
  visit.compareGames("somebody who is made up")
  visit.close

proc leadEngland(memory: OriginalMemory) =
  ## Let the manager of Arsenal have England too.
  var team = memory.readClub(england)
  team.manager = memory.readClub(arsenal).manager
  memory.writeClub(england, team)

proc useButtons(isInDeal: bool) =
  ## What a person can do with his own players, those of others, and those of his country. While a
  ## deal is made about somebody, no other can begin.
  let visit = newTeamVisit(mainMenu, proc (memory: OriginalMemory) =
    memory.leadEngland
    if isInDeal: memory.write(dealingAt, 1'u8))
  visit.parts.doors.isDealing = isInDeal
  let ours = visit.game.clubs[arsenal].squad[3].get
  let capped = visit.game.clubs[england].squad[0].get
  for id in [ours, capped, PlayerId(1000)]:
    let where = "player " & $id
    visit.openPlayer(id, where, proc (pages: Pair) =
      for number in ord(manage) .. ord(callUp):
        if not pages.original.has(number): continue
        pages.press(number, where & ", action " & $number)
        pages.goBackTo(where, proc (): bool = pages.original.has(ord(careerTopic)))
      pages.press(doneControl, where & ", leaving"))
  visit.compareGames("what can be done")
  visit.close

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

suite "the page of a player in a world":
  comparedTest "is the original's on the first day":
    lookAtSome(mainMenu.makePath)

  comparedTest "is the original's for players with everything that can be said":
    lookAtSome(mainMenu.makePath, makeUpPlayers)

  comparedTest "is the original's in the middle of a season":
    if fileExists(seasonState): lookAtSome(seasonState) else: skip()

  comparedTest "is the original's before a match and during it":
    for state in [matchDay, inMatch]:
      let visit = newTeamVisit(state)
      for team in [arsenal, england]:
        for member in visit.game.clubs[team].squad[0 .. 2]: visit.lookAt(member.get)
      visit.compareGames($state)
      visit.close

  comparedTest "is the original's for a player who is made up":
    lookAtMadeUp()

  comparedTest "leads to what the original's does":
    useButtons(isInDeal = false)

  comparedTest "is the original's while a deal is made":
    useButtons(isInDeal = true)

suite "the words on the page of a player":
  test "name his places and his time out as in the original":
    check listWrongTexts() == newSeq[string]()
