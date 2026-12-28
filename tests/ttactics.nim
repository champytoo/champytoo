## The port's page of a team's tactics against the original's.

import std/[options, os]
import host/[computer, input, live_game, live_match, processor]
import original_saves/[addresses, original_memory]
import sim/[clubs, formations, lists, matches]
import ui/tactics
from sim/lineups import takeFormation
import pairs, player, states, suites

const
  showTacticsAt = 0x6CBDC'u32
  fillSquad = 0x65DB0'u32 ## makes up players for a team that has too few
  nobodyLeavesAt = 0xA44965'u32.listed ## or pages without a manager close by themselves
  arsenal = ClubId(592)
  firstTeam = 5 ## those before are no real teams
  teamStep = 97
  noControl = 0
  yesControl = 1
  freeShirt = 15 ## that nobody wears
  seasonState = seasonFolder / "1998-02"

  # What to drag where, and with which button.
  places = [(2, 20, leftButton), (0, 13, leftButton), (3, 30, leftButton), (9, 0, leftButton),
            (4, 18, rightButton), (5, 7, rightButton), (6, 0, rightButton), (7, 28, leftButton),
            (8, 8, leftButton), (10, 9, leftButton), (1, 21, rightButton), (1, 26, leftButton),
            (1, 1, leftButton), (3, 21, rightButton)]
  placesInMatch = [(2, 13, leftButton), (6, 30, rightButton)]
  exchanges = [(1, 2), (12, 13), (3, 12), (13, 4), (5, doneControl), (3, 14), (15, 6), (14, 7)]
  exchangesOfKeepers = [(12, 0), (3, 11)] ## so that somebody else gets his place

  captains = dutyTargets[captaincy]
  penaltyTakers = dutyTargets[penalties]
  cornerTakers = dutyTargets[corners]
  freeKickTakers = dutyTargets[freeKicks]
  marks = [(captains, captains + 4), (captains + 4, nameTarget + 6),
           (captains + 6, nameTarget + 13), (captains + 6, doneControl),
           (penaltyTakers + 8, penaltyTakers + 1), (penaltyTakers + 1, nameTarget + 2),
           (cornerTakers + 10, nameTarget + 8), (cornerTakers + 8, cornerTakers + 9),
           (freeKickTakers + 7, nameTarget + 10)]
  shootoutMarks = [(penaltyTakers + 8, penaltyTakers + 2), (penaltyTakers + 2, nameTarget + 9),
                   (penaltyTakers + 3, penaltyTakers + 10)]

proc dress(memory: OriginalMemory; team: ClubId) =
  ## Give the first players of the squad the shirts, but one to nobody, and name the captain.
  var club = memory.readClub(team)
  for number, shirt in club.shirts.mpairs:
    shirt.wearer = if number == freeShirt: none(PlayerId) else: club.squad[number - 1]
  club.captain = 1
  club.isCaptainChosen = false
  memory.writeClub(team, club)

proc newTacticsPair(snapshot: string; change: proc (memory: OriginalMemory) = nil): Pair =
  result = newPair(snapshot, proc (memory: OriginalMemory) =
    memory.write(nobodyLeavesAt, 1'u8)
    if change != nil: change(memory))
  result.ignoresAnswers = true

proc open(pair: Pair; team: ClubId; where: string; side = homeSide; isShootout = false) =
  pair.begin(showTacticsAt, {eax: int(team), edx: ord(side), ebx: ord(isShootout)}, where)

proc pressLeftHalf(pair: Pair; number: int; where: string) =
  pair.act(where, proc (player: Player) = player.pressLeftHalf(number))

proc checkButtons(pair: Pair; where: string) =
  ## Every formation and style, there and back.
  for (number, count) in [(formationTarget, allFormations.len), (styleTarget, styles.len)]:
    let button = where & ", button " & $number
    for i in 0 .. count: pair.press(number, button & ", " & $i)
    for i in 0 .. count: pair.pressLeftHalf(number, button & " back, " & $i)

proc drag(pair: Pair; number, target: int; where: string; button = leftButton) =
  ## Drag a control onto another, and leave the message that this may lead to.
  let place = where & ", from " & $number & " to " & $target
  pair.act(place, proc (player: Player) = player.drag(number, target, button))
  if not pair.original.has(formationTarget): pair.press(doneControl, place & ", message")

proc dragAll(pair: Pair; list: openArray[(int, int)]; where: string) =
  for (number, target) in list: pair.drag(number, target, where)

proc movePlayers(pair: Pair; list: openArray[(int, int, MouseButton)]; where: string) =
  for (player, place, button) in list:
    pair.drag(playerTarget + player, placeTarget + place, where, button)

proc checkPage(state: State) =
  ## Everything on the page before a match.
  let (pair, where) = (newTacticsPair(state.makePath, proc (memory: OriginalMemory) =
    memory.dress(arsenal)), $state)
  pair.open(arsenal, where)
  pair.dragAll(marks, where)
  pair.movePlayers(places, where)
  pair.drag(playerTarget + 2, doneControl, where)
  for number in [undoTarget, rulesTarget, doneControl, nameTarget, doneControl]:
    pair.press(number, where & ", button " & $number)
  pair.checkButtons(where)
  pair.drag(marks[0][0], marks[0][1], where)
  require pair.press(doneControl, where & ", done").isSome
  pair.compareEverything

proc checkShootout() =
  let pair = newTacticsPair(matchDay.makePath,
                              proc (memory: OriginalMemory) = memory.dress(arsenal))
  pair.open(arsenal, "a shootout", isShootout = true)
  pair.dragAll(shootoutMarks, "a shootout")
  require pair.press(doneControl, "a shootout, done").isSome
  pair.compareEverything

proc addDeeds(memory: OriginalMemory) =
  ## Let some players of Arsenal have been shown cards, scored, or be hurt, and one be the best.
  var match = memory.readMatch
  match.bestShirt = 8
  match.bestTeam = some(arsenal)
  template appearances: untyped = match.teams[match.findSide(arsenal).get].appearances
  for (number, status, minuteOff, yellowCards, redCard) in [
      (1, playing, 0, 0, 0), (2, sentOff, 17, 1, 1), (5, injured, 21, 0, 0), (8, playing, 0, 1, 0),
      (9, sentOff, 25, 2, 1), (10, playing, 0, 1, 0)]:
    appearances[number].status = status
    appearances[number].minuteOff = minuteOff
    appearances[number].yellowCards = yellowCards
    appearances[number].redCard = redCard
    appearances[number].rating = number mod 10
    appearances[number].goals = number mod 3
  memory.writeMatch(match)

proc checkMatch(answer: int) =
  ## Bring players on during a match, and answer the question at the end.
  let (pair, where) = (newTacticsPair(inMatch.makePath, addDeeds), "in a match")
  let match = pair.original.computer.memory.readMatch
  for side, team in match.teams:
    if team.club.get != arsenal:
      pair.open(team.club.get, where & ", the opponent", side)
      pair.press(doneControl, where & ", the opponent, done")
  pair.open(arsenal, where, match.findSide(arsenal).get)
  pair.dragAll(exchanges, where)
  for number in [formationTarget, undoTarget]: pair.press(number, where & ", button " & $number)
  pair.dragAll(exchangesOfKeepers, where)
  pair.press(formationTarget, where & ", another formation")
  pair.movePlayers(placesInMatch, where)
  require pair.press(doneControl, where & ", done").isNone # but a question
  require pair.press(answer, where & ", answer").isSome
  pair.compareEverything

proc checkGap() =
  ## Without No. 8 a team that attacks in 5-3-2 stands like one that does not. The page still knows
  ## which it was if he goes while it is open, as he does when he is lent from his own page.
  const (attacking, tellsApart) = (14, 8)
  let pair = newTacticsPair(mainMenu.makePath, proc (memory: OriginalMemory) =
    memory.dress(arsenal)
    var club = memory.readClub(arsenal)
    club.takeFormation(attacking)
    memory.writeClub(arsenal, club))
  pair.open(arsenal, "a gap")
  pair.press(nameTarget, "a gap, the page of a player")
  for player in [pair.original, pair.port]:
    var club = player.computer.memory.readClub(arsenal)
    club.shirts[tellsApart].wearer = none(PlayerId)
    player.computer.memory.writeClub(arsenal, club)
  pair.press(doneControl, "a gap, back")
  pair.press(doneControl, "a gap, done")
  pair.compareEverything

proc checkTeams(snapshot: string) =
  ## Every so many teams from everywhere: some with shirts, some of these with made-up players.
  let pair = newTacticsPair(snapshot)
  let count = pair.original.computer.memory.readGame.clubs.len
  for number in countup(firstTeam, count - 1, teamStep):
    let (team, where) = (ClubId(number), "team " & $number)
    if number mod 3 == 0: pair.begin(fillSquad, {eax: number, edx: 0}, where & ", filling")
    if number mod 2 == 0:
      for player in [pair.original, pair.port]: player.computer.memory.dress(team)
    pair.open(team, where)
    pair.press(doneControl, where & ", done")
  pair.compareEverything

suite "the page of tactics":
  test "is the original's before a match":
    for state in [mainMenu, matchDay]: checkPage(state)

  test "keeps the formation when a player goes meanwhile":
    checkGap()

  test "is the original's before a shootout":
    checkShootout()

  test "is the original's during a match":
    for answer in [noControl, yesControl]: checkMatch(answer)

  test "is the original's for teams from everywhere":
    checkTeams(mainMenu.makePath)

  test "is the original's in the middle of a season":
    if fileExists(seasonState): checkTeams(seasonState) else: skip()
