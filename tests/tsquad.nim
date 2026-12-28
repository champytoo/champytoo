## The port's page of a team against the original's.

import std/[options, os, sequtils]
import host/[computer, processor, snapshot]
import original_saves/[addresses, game_reader, original_memory]
import sim/[clubs, lists, squads, teams]
from sim/games import Game
import ui/squad
import match_days, pairs, player, states, suites

const
  showSquad = 0x76154'u32
  clubsAt = 0x585260'u32.listed
  clubSize = 0x5BA
  dutiesAt = 0x167 ## the captain, and so on
  duties = [(0, 2'u8), (2, 3), (4, 2), (14, 8)] ## how far after that, whose shirt
  nobodyLeavesAt = 0xA44965'u32.listed ## or pages without a manager close by themselves
  openSquadsAt = 0xA44964'u32.listed
  arsenal = 592
  england = 755
  firstTeam = 5 ## those before are no real teams
  topicCount = ord(high(SquadTopic)) + 1
  mostLoans = 4 ## to look at both teams of
  mostSteps = 30
  squadControl = 2 ## in the main menu, and then the first team
  firstChoice = 0
  emptyPlace = (x: 320, y: 88) ## a place without a control
  seasonState = seasonFolder / "1998-02" ## when some contracts are about to end

  # What to drag where; -1 is where no control is.
  nowhere = -1
  shirtMoves = [(64, 0), (65, 3), (66, 5), (3, 5), (64, 7), (74, 33), (0, 12), (75, 14), (65, 14),
                (14, 65), (12, 3), (79, 20), (14, 20), (20, nowhere), (66, nowhere), (66, 66),
                (9, 1), (5, 5), (68, 40)]

proc prepare(memory: OriginalMemory) =
  ## Let pages wait for the player although nobody has a team, and the original write three dashes
  ## for a player who loses his shirt, as it does for the others without one. Name a captain and
  ## others for their duties.
  memory.write(nobodyLeavesAt, 1'u8)
  memory.lengthenDash
  for (offset, shirt) in duties:
    memory.write(clubsAt + uint32(arsenal * clubSize + dutiesAt + offset), shirt)

proc newSquadPair(snapshot: string): Pair =
  result = newPair(snapshot, prepare)
  result.ignoresAnswers = true

proc open(pair: Pair; team: int; where: string): bool =
  ## Show the page of a team in both; true if there is one.
  pair.begin(showSquad, {eax: team}, where).isNone

proc pressTopic(pair: Pair; isBackward: bool; where: string) =
  pair.act(where, proc (player: Player) =
    if isBackward: player.pressLeftHalf(ord(topicButton)) else: player.press(ord(topicButton)))

proc checkTopics(pair: Pair; where: string) =
  ## Go through all that the list can tell, there and back.
  for isBackward in [false, true]:
    for i in 1 .. topicCount:
      pair.pressTopic(isBackward, where & ", topic " & $i & (if isBackward: " back" else: ""))

proc dragShirt(pair: Pair; number, target: int; where: string) =
  pair.act(where, proc (player: Player) =
    if target == nowhere: player.dragTo(number, emptyPlace.x, emptyPlace.y)
    else: player.drag(number, target))

proc checkShirts(pair: Pair; where: string) =
  ## Give shirts to players, exchange them, and take them away.
  for (number, target) in shirtMoves:
    pair.dragShirt(number, target, where & ", shirt " & $number & " to " & $target)
  pair.pressTopic(isBackward = false, where & ", a topic after the shirts")

proc isFirstPage(player: Player): bool =
  ## Does it show the page of the team that it began with?
  player.computer.memory.read(openSquadsAt, uint8) == 1 and player.has(ord(topicButton))

proc followButtons(pair: Pair; where: string) =
  ## Open each page that a button leads to, and come back.
  for number in toSeq(ord(generalButton) .. ord(tablesButton)) & nameTarget:
    let place = where & ", button " & $number
    pair.press(number, place)
    var steps = 0
    while not pair.original.isFirstPage:
      inc steps
      require steps < mostSteps
      pair.press(doneControl, place & ", back")

proc checkTeam(snapshot: string; team: int; where: string) =
  ## Everything on one page.
  let pair = newSquadPair(snapshot)
  require pair.open(team, where)
  pair.checkTopics(where)
  if pair.original.isDraggable(shirtTarget): pair.checkShirts(where)
  pair.followButtons(where)
  require pair.press(doneControl, where & ", done").isSome
  pair.compareEverything

proc listLoanTeams(game: Game): seq[ClubId] =
  ## The two teams of a few players who are on loan.
  result = @[]
  for id, player in game.players:
    if player.club.isNone or player.loanClub.isNone or not player.isOnLoan: continue
    if game.clubs[player.club.get].hasPlayer(id) and result.len < 2 * mostLoans:
      result.add [player.club.get, player.loanClub.get]

proc listTeams(game: Game; step: int): seq[ClubId] =
  ## Every so many teams from everywhere, some with reserves, some that lend or borrow players, and
  ## one that exists no more.
  let teams = toSeq(game.clubs.ids)[firstTeam .. ^1]
  let withReserves = teams.filterIt(game.clubs[it].reserves.isSome)
  for i in countup(0, teams.high, step): result.add teams[i]
  for i in countup(0, withReserves.high, step div 50 + 1): result.add withReserves[i]
  result.add game.listLoanTeams
  result.add teams.filterIt(game.clubs[it].continent == some(defunct))[0]

proc checkTeams(snapshot: string; step: int) =
  ## Look at teams from everywhere, at each about something else.
  let pair = newSquadPair(snapshot)
  let teams = pair.original.computer.memory.readGame.listTeams(step)
  for i, team in teams:
    let where = "team " & $team
    if not pair.open(int(team), where): continue
    if pair.original.has(ord(topicButton)): # or it is a message
      let steps = i mod topicCount
      let isBackward = steps > topicCount div 2
      for _ in 1 .. (if isBackward: topicCount - steps else: steps):
        pair.pressTopic(isBackward, where)
    pair.press(doneControl, where)
  pair.compareEverything

proc apply(pair: Pair; where: string) =
  ## Ask the first team without a manager for his job, and leave all pages that this leads to.
  let game = pair.original.computer.memory.readGame
  let vacant = toSeq(game.clubs.ids).filterIt(game.isPlayed(it) and
    game.clubs[it].manager.isNone and not game.clubs[it].isReserveTeam)
  require vacant.len > 0
  require pair.open(int(vacant[0]), where)
  pair.press(ord(applyButton), where & ", applying")
  var steps = 0
  while not pair.original.isFirstPage:
    inc steps
    require steps < mostSteps
    let first = pair.original.controlNumbers[0] # whoever applies, or the way on
    pair.press(first, where & ", going on with " & $first)
  pair.press(doneControl, where)
  pair.compareEverything

suite "the page of a team":
  test "is the original's on the first day":
    checkTeam(mainMenu.makePath, arsenal, "Arsenal")
    checkTeam(mainMenu.makePath, england, "England")

  test "is the original's before a match":
    checkTeam(matchDay.makePath, arsenal, "Arsenal")
    checkTeam(matchDay.makePath, england, "England")

  test "is the original's during a match":
    let pair = newSquadPair(inMatch.makePath)
    for team in [arsenal, england]:
      require pair.open(team, "in a match, team " & $team)
      pair.checkTopics("in a match, team " & $team)
      require pair.press(doneControl, "in a match").isSome
    pair.compareEverything

  test "leads to a job as the original's does":
    newSquadPair(mainMenu.makePath).apply("a job")

  test "has no job for anybody if nobody plays":
    newSquadPair(unattended.makePath).apply("no job")

  test "is the original's for teams from everywhere":
    checkTeams(mainMenu.makePath, 211)

  test "is the original's in the middle of a season":
    if fileExists(seasonState): checkTeams(seasonState, 211) else: skip()

  test "is not clicked by a button that was held while it opened":
    let pair = newSquadPair(mainMenu.makePath)
    for number in [squadControl, firstChoice, doneControl]:
      pair.act("holding the button on " & $number, proc (player: Player) = player.hold(number))
    pair.close

  test "is shown again after going on from a snapshot of a player's page":
    let player = restore(mainMenu)
    for number in [squadControl, firstChoice, nameTarget]: player.press(number)
    let path = newFolder() / "snapshot"
    player.computer.saveSnapshot(player.original.program, path)
    let other = newPlayer()
    other.computer.restoreSnapshot(path)
    other.wait
    let pair = Pair(original: player, port: other)
    player.press(doneControl)
    pair.comparePages("after going on")
    check other.computer.memory.read(openSquadsAt, uint8) == 1
    for either in [player, other]: either.press(nameTarget)
    pair.comparePages("the player after going on")
