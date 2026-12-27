## The matches of a day, held by the port in the place of the original's routine.

import std/[options, strutils]
import ../mode/match_day
import ../sim/[contests, fixtures, match_ratings]
import ../ui/display
import aftermath_bridge, computer, fixes, guest_memory, interrupted_match, layout, live_fixtures,
       live_game, live_match, match_names, match_stage, new_players_bridge, original_backstage,
       photos, processor, stand_ins, watched_matches

type HostedDay = ref object of MatchDay
  ## A match that is held in the memory of the original.
  computer: Computer
  registers: Registers
  stage: Watched
  before: string ## what comes back into the memory when the match is over

const
  holdMatchAt = 0x537B4'u32
  rateAt = 0x1E6B0'u32
  pickPhoto = 0x79834'u32
  photoStaysAt = 0xA44981'u32.listed ## whether all pages have the photo of the match behind them
  photoNameSize = 80
  # What the original notes about whoever wears a shirt before a match, and brings back afterwards.
  notesAt = 0x162'u32
  keptNotesAt = 0x164'u32
  notesSize = 2
  notYet = -1

func mistakes(kept: set[Bug]): set[OldMistake] =
  if wrongFouler in kept: result.incl OldMistake.foulsForOther
  if Bug.hushedCrowd in kept: result.incl OldMistake.hushedCrowd
  if watchedMatchesDiffer in kept: result.incl ratedOnce

proc moveNotes(memory: GuestMemory; contest: Contest; source, target: Address) =
  for side in MatchSide:
    for shirt in 1 .. contest.lastShirt:
      let wearer = contest.clubOf(side).shirts[shirt].wearer
      if wearer.isNone: continue
      let start = wearer.get.placeOf.address
      memory.writeBytes(start + target, memory.readBytes(start + source, notesSize))

method handOver(day: HostedDay; contest: var Contest) = day.stage.write(contest)

method takeBack(day: HostedDay; contest: var Contest) = day.stage.read(contest)

method begin(day: HostedDay; contest: var Contest; step: DayPart) =
  day.handOver(contest)
  if step in nameHomeByComputer .. nameAwayByPerson: day.stage.readEmployers(contest)
  if step > playThrough: day.computer.writeNameNumbers(contest)
  if day.computer.isInside(day.registers): return
  day.computer.note(day.registers, Interruption(step: step, before: day.before))
  if step == playThrough: contest.rememberIn(day.computer)

method letIn(day: HostedDay; contest: var Contest) =
  let computer = day.computer
  computer.fillGround(contest)
  day.handOver(contest)
  computer.memory.moveNotes(contest, notesAt, keptNotesAt)
  if contest.isShown: computer.call(pickPhoto, {eax: int(contest.match.venue)})
  computer.memory.write(photoStaysAt, 1'u8)
  for team in contest.match.teams: computer.call(fillUpAt, {eax: int(team.club.get), edx: 1})
  day.takeBack(contest)

method settle(day: HostedDay; contest: var Contest) =
  day.computer.settle(day.stage, contest)
  day.computer.sitOut(day.stage, contest)
  day.handOver(contest)
  for team in contest.match.teams: day.computer.call(sendAwayAt, {eax: int(team.club.get)})
  day.takeBack(contest)

proc readFixture(memory: GuestMemory; place: int): Fixture =
  ## One of the matches of today.
  memory.readFixtures(memory.readToday.get)[place]

proc setUp(day: HostedDay; contest: var Contest; fixture: Fixture) =
  ## Begin with nothing but what the calendar says of a match.
  let memory = day.computer.memory
  memory.clearMatch
  var match = memory.readMatch
  match.competition = some(fixture.competition)
  match.round = fixture.round
  match.venue = fixture.ground
  match.showing = if fixture.isToBeShown: wholeMatch else: notShown
  match.teams[homeSide].score = Score(halfTime: notYet, fullTime: notYet, extraTime: notYet,
                                      shootout: notYet)
  for side, team in match.teams.mpairs: team.club = some(fixture.teams[side])
  memory.writeMatch(match)
  day.takeBack(contest)
  day.computer.weighMatch(contest)
  if contest.match.rules.isSecondLeg:
    let goals = contest.game.findFirstLeg(fixture,
      proc (date: Date; club: Option[ClubId]): seq[Fixture] = memory.readFixtures(date, club))
    for side in MatchSide: contest.team(side).firstLegGoals = goals[side]
  for side in MatchSide: contest.clubOf(side).matchPhase = beforeMatch

proc finish(day: HostedDay; contest: var Contest; fixture: Fixture; hasReport: bool) =
  ## Store how the match ended, and bring back what was there before.
  let memory = day.computer.memory
  for side in MatchSide: contest.clubOf(side).matchPhase = noMatch
  day.handOver(contest)
  memory.keepPlayed(fixture.place)
  var played = fixture
  played.isPlayed = true
  played.decision = contest.match.decision
  for side in MatchSide: played.goals[side] = contest.team(side).goals
  if hasReport: played.report = some(memory.countReport)
  memory.storeResult(played)
  memory.moveNotes(contest, keptNotesAt, notesAt)
  memory.write(photoStaysAt, 0'u8)
  let photo = day.before[^photoNameSize .. ^1]
  memory.bringBack(KeptPhoto(photo.strip(leading = false, chars = {'\0'})))
  memory.bringBackPlaces(day.before)

proc hold(day: HostedDay; contest: var Contest; place: int) =
  ## Hold a match of today, or go on with it.
  let (computer, memory) = (day.computer, day.computer.memory)
  let fixture = memory.readFixture(place)
  let interruption = computer.findInterruption(day.registers, matchPlacesSize() + photoNameSize)
  var first = letFansIn
  if interruption.isSome:
    first = interruption.get.step
    day.before = interruption.get.before
    day.takeBack(contest)
  else:
    day.before = memory.keepPlaces & string(memory.keepPhoto).alignLeft(photoNameSize, '\0')
    day.setUp(contest, fixture)
  let isPlayed = day.holdMatch(contest, first)
  day.finish(contest, fixture, hasReport = isPlayed)

proc holdMatches*(computer: Computer; display: Display; kept: set[Bug]) =
  ## Take over every match from now on. `eax` is its place among those of today.
  let stage = computer.newWatched(display, kept)
  let backstage = computer.newBackstage
  computer.standInFor(holdMatchAt, proc (computer: Computer; registers: Registers): int32 =
    let day = HostedDay(computer: computer, registers: registers, stage: stage, display: display,
                        backstage: backstage, callsLateCupTied: lateSigningsCupTied in kept,
                        pagesChangeLuck: watchedMatchesDiffer in kept)
    var contest = Contest(stage: stage, mistakes: kept.mistakes)
    day.hold(contest, registers.readShort(eax)))
  computer.standInFor(rateAt, proc (computer: Computer; registers: Registers): int32 =
    var contest = Contest(stage: stage, mistakes: kept.mistakes)
    stage.read(contest)
    contest.rateEverybody(isFinal = (registers[eax] and 0xFF) != 0)
    computer.memory.writeMatch(contest.match)
    computer.writeNameNumbers(contest))
