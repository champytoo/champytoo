## The original's page of a match that somebody watches, and the lines that it shows about it.

import std/[options, sequtils]
import ../sim/[contests, course]
import ../ui/names
import computer, guest_memory, layout, live_match, match_stage, processor

type
  Watched* = ref object of MatchStage
    ## A match that is shown. The original gets to see it as it stands before each of its routines,
    ## and what it changes, such as the state of the random numbers, counts afterwards.
    passage: int ## of the minute
    minuteBegun: int ## in milliseconds
    isNewPart: bool
  Line = object
    ## A routine that says what has happened.
    routine: Address
    arguments: seq[int] ## the first four in registers

const
  drawPage = 0x5A3B0'u32
  drawClock = 0x5AE48'u32
  drawPressure = 0x5AEA4'u32
  putPartBack = 0x1AFD4'u32
  readKey = 0x139E8'u32
  readButton = 0x1367C'u32
  readTime = 0x1E404'u32
  ratePlayers = 0x1E6B0'u32
  showRatings = 0x20868'u32
  letChangeTeam = 0x6F940'u32
  letChooseTeam = 0x6CBDC'u32
  nameOf = 0x67598'u32
  hasShortName = 0x6786C'u32
  shortName = 3

  drawAll = 1 ## or else only what changes
  pressuresAt = 0xA41EC0'u32.listed
    ## 1 or 2 for the side that was near the other's goal, the last time first
  pressureCount = 30
  movedPressures = 20
  waitingLinesAt = 0xA42B18'u32.listed ## those to be shown only if something comes of them
  isLineShownAt = 0xA42B19'u32.listed
  isFastAt = 0xA42B1A'u32.listed
  textAt = messagePlace
  otherTextAt = messagePlace + 0x300
  noStopping: array[Stopping, int] = [0, -1, -2, -3]
  attempts: array[Attempt, int] = [48, 2, 10, 18, 50, 52]
  passageTime = 150 ## milliseconds

func arrange(side: MatchSide; numbers: varargs[int, ord]): seq[int] = @[ord(side)] & @numbers

func describeBall(event: Event): seq[int] =
  ## Somebody plays the ball, or stops it.
  if event.kind == ballPlayed:
    event.side.arrange(event.shirt, taskOf(event.delivery, giver).numberOf, event.chance,
                       event.zone, event.target, event.restart)
  else:
    let task = if event.stopping == byDuty: event.task.numberOf else: noStopping[event.stopping]
    let chance = if event.stopping == byMistake: blunder elif event.endsChance: goodChance
                 else: noChance
    event.side.arrange(event.shirt, task, chance, event.zone, event.restart, event.outcome)

func describeChange(event: Event): int =
  ## The number of the line for a change: with substitutions, how many, or without.
  const (linesEach, withoutSubstitution) = (2, 6)
  if event.coming.len == 0: ord(event.change) + withoutSubstitution
  else: linesEach * ord(event.change) + ord(event.coming.len > 1)

func describe(event: Event): Line =
  ## The routine for an event, and what it wants to know.
  let (side, shirt, restart) = (event.side, event.shirt, event.restart)
  func line(routine: Address; arguments: seq[int]): Line = Line(routine: routine,
                                                                arguments: arguments)
  case event.kind
  of kickOffEvent: line(0x5AF50, side.arrange(event.given))
  of setPieceGiven: line(0x5B120, side.arrange(event.given))
  of setPieceDenied: line(0x5B22C, side.arrange(event.given))
  of ballPlayed: line(0x5B338, event.describeBall)
  of ballStopped: line(0x5BAC8, event.describeBall)
  of shotTaken: line(0x5C110, side.arrange(shirt, event.other, attempts[event.attempt], event.zone,
                                           restart))
  of ownGoalNear: line(0x5C418, side.arrange(shirt, event.other, attempts[event.attempt],
                                             event.zone, restart))
  of goalScored: line(0x5C608, side.arrange(shirt, event.height, event.finish,
                                            event.isOwnGoal, restart))
  of goalDisallowed: line(0x5C870, side.arrange(restart))
  of shotMissed: line(0x5C8DC, side.arrange(shirt, event.height, event.miss, restart))
  of shotSaved: line(0x5CB60, side.arrange(shirt, event.height, event.save, restart))
  of foulCommitted: line(0x5CD08, side.arrange(shirt, event.foul, event.other,
                                               event.isPenalty, event.isLastMan,
                                               event.isInAir))
  of cardShown: line(0x5CFCC, side.arrange(shirt, event.card))
  of playerInjured: line(0x5D130, side.arrange(shirt, event.gravity))
  of teamChanged: line(0x5D220, side.arrange(event.describeChange, int(textAt), int(otherTextAt)))
  of halfEnded: line(0x5D2BC, @[])
  of matchEnded: line(0x5D354, @[])
  of normalTimeEnded: line(0x5D3EC, @[])
  of extraHalfEnded: line(0x5D484, @[])
  of shootoutBegun: line(0x5D51C, @[])
  of wonByAwayGoals: line(0x5D588, @[ord(side)])
  of wonByPenalties: line(0x5D614, @[ord(side)])
  of wonBySuddenDeath: line(0x5D6A0, @[ord(side)])

template tell(stage: Watched; contest: var Contest; work: untyped) =
  ## Let the original do something with the match as it stands now.
  let computer {.inject.} = stage.computer
  stage.write(contest)
  work
  stage.read(contest)

proc nameFor(computer: Computer; player: PlayerId; club: ClubId): string =
  ## How the page calls a player.
  let isShort = (computer.call(hasShortName, {eax: int(player), edx: int(club)}) and 0xFF) == 0
  let name = computer.call(nameOf, {eax: int(player), edx: if isShort: shortName else: 0})
  computer.memory.readText(cast[Address](name))

proc writeNames(computer: Computer; players: seq[PlayerId]; club: ClubId; address: Address) =
  computer.memory.writeBytes(address, players.mapIt(computer.nameFor(it, club)).joinNames & "\0")

method report*(stage: Watched; contest: var Contest; event: Event) =
  const registers = [eax, edx, ebx, ecx]
  let line = event.describe
  let inRegisters = min(line.arguments.len, registers.len)
  stage.tell(contest):
    if event.kind == teamChanged:
      let club = contest.team(event.side).club.get
      computer.writeNames(event.coming, club, textAt)
      computer.writeNames(event.leaving, club, otherTextAt)
    computer.call(line.routine, registers.toSeq[0 ..< inRegisters].zip(line.arguments),
                  line.arguments[inRegisters .. ^1])

method beginPart*(stage: Watched; contest: var Contest) =
  stage.tell(contest):
    for i in 0 ..< pressureCount: computer.memory.write(pressuresAt + uint32(i), uint8(i mod 2 + 1))
    computer.call(drawPage, {eax: drawAll})

method beginPlay*(stage: Watched; contest: var Contest) =
  stage.isNewPart = true
  stage.tell(contest):
    computer.call(drawClock, noRegisters)
    computer.call(drawPressure, noRegisters)

method beginPassage*(stage: Watched; contest: var Contest; isSetPiece: bool) =
  let memory = stage.computer.memory
  if stage.isNewPart:
    memory.write(isFastAt, 0'u8)
    stage.passage = 0
  stage.isNewPart = false
  if stage.passage == 0: stage.minuteBegun = stage.computer.call(readTime, noRegisters)
  if isSetPiece: return
  memory.write(waitingLinesAt, 0'u8)
  if memory.read(isLineShownAt, uint8) != 0:
    memory.write(isLineShownAt, 0'u8)
    stage.computer.call(putPartBack, {eax: 1})

method notePressure*(stage: Watched; contest: var Contest; side: MatchSide) =
  let memory = stage.computer.memory
  let before = memory.readBytes(pressuresAt, movedPressures - 1)
  memory.writeBytes(pressuresAt, char(ord(side) + 1) & before)
  stage.computer.call(drawPressure, noRegisters)

method beginMinute*(stage: Watched; contest: var Contest) =
  stage.tell(contest): computer.call(drawClock, noRegisters)

method noteIncident*(stage: Watched; contest: var Contest) =
  stage.tell(contest): computer.call(drawPage, {eax: 0})

proc showStop(stage: Watched; contest: var Contest; title: string) =
  ## Show the ratings and all else about the match until somebody wants to go on.
  stage.tell(contest):
    computer.call(ratePlayers, {eax: 0})
    computer.memory.writeBytes(textAt, title & "\0")
    computer.call(showRatings, {eax: int(textAt)})

proc isStopped(stage: Watched): bool =
  ## Wait until the passage has taken its time. Returns whether somebody stops the match.
  let computer = stage.computer
  var key = computer.call(readKey, {eax: 0}) and 0xFF
  if key == ord(' '):
    computer.memory.write(isFastAt, 1 - computer.memory.read(isFastAt, uint8))
    key = 0
  while true:
    if (computer.call(readButton, noRegisters) and 0xFFFF) != 0 or key != 0: return true
    let speed = if computer.memory.read(isFastAt, uint8) == 0: 1 else: 3
    let time = (stage.passage + 1) * passageTime div speed
    if computer.call(readTime, noRegisters) - stage.minuteBegun >= time: return false

method wait*(stage: Watched; contest: var Contest; passage: int) =
  stage.passage = passage
  stage.write(contest) # somebody may save the game now
  if stage.isStopped and stage.computer.memory.read(waitingLinesAt, uint8) == 0:
    let minute = contest.match.minute
    stage.showStop(contest, $minute & " min" & (if minute > 1: "s" else: ""))
    stage.tell(contest): computer.call(drawPage, {eax: 0})
  stage.passage = (passage + 1) mod passagesInMinute

method takeBreak*(stage: Watched; contest: var Contest) =
  stage.showStop(contest, case contest.match.period
                          of firstHalf: "Half Time"
                          of secondHalf: "Normal Time"
                          of firstExtraTime: "H/T Extra Time"
                          of secondExtraTime, shootout: "")

method askForChange*(stage: Watched; contest: var Contest; side: MatchSide) =
  stage.tell(contest):
    computer.call(ratePlayers, {eax: 0})
    computer.call(letChangeTeam, {eax: int(contest.team(side).club.get), edx: ord(side)})
    computer.call(drawPage, {eax: 0})

method askForPenaltyTakers*(stage: Watched; contest: var Contest; side: MatchSide) =
  stage.tell(contest):
    computer.call(letChooseTeam, {eax: int(contest.team(side).club.get), edx: ord(side), ebx: 1})

method beginShootout*(stage: Watched; contest: var Contest) =
  stage.tell(contest): computer.call(drawPage, {eax: drawAll})
