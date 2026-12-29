## The pages of players of a world, and what they lead to, against the original's.

import std/[options, os, random]
import known_runs, pairs, player, states, suites, visits, walks, world_days
import host/[computer, live_game, processor]
import original_saves/[addresses, original_memory]
import sim/[games, teams]
import sim/players/injuries
import sim/teams/positions
import ui/[player, position_names, wording]

const
  describePlaces = 0x66F84'u32
  describeAbsenceAt = 0x35E84'u32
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
