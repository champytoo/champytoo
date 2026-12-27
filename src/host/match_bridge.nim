## The course of a match by the port's rules, in the place of the original's.

import ../sim/[contests, course, day_levels, match_plans, match_ratings]
import ../ui/display
import computer, fixes, live_match, live_random, match_names, match_stage, processor, stand_ins,
       watched_matches

const
  playCourseAt = 0x5422C'u32
  findWishAt = 0x71E28'u32
  findLevelsAt = 0x72A9C'u32
  rateAt = 0x1E6B0'u32

func mistakes(kept: set[Bug]): set[OldMistake] =
  if wrongFouler in kept: result.incl OldMistake.foulsForOther
  if Bug.hushedCrowd in kept: result.incl OldMistake.hushedCrowd
  if watchedMatchesDiffer in kept: result.incl ratedOnce

proc playMatches*(computer: Computer; display: Display; keptBugs: set[Bug]) =
  ## Take over the course of every match from now on, and the ratings of its players.
  let stage = computer.newWatched(display, keptBugs)
  computer.standInFor(playCourseAt, proc (computer: Computer; registers: Registers): int32 =
    var contest = Contest(stage: stage, mistakes: keptBugs.mistakes)
    stage.read(contest)
    if contest.isShown: contest.rememberIn(computer)
    contest.playMatch
    stage.write(contest))
  computer.standInFor(rateAt, proc (computer: Computer; registers: Registers): int32 =
    var contest = Contest(stage: stage, mistakes: keptBugs.mistakes)
    stage.read(contest)
    contest.rateEverybody(isFinal = (registers[eax] and 0xFF) != 0)
    computer.memory.writeMatch(contest.match)
    computer.writeNameNumbers(contest))

func readSide(registers: Registers): MatchSide =
  if (registers[eax] and 0xFF) == 0: homeSide else: awaySide

proc prepareMatches*(computer: Computer) =
  ## Take over what the computer managers want from a match, and how well everybody can play in it.
  let stage = MatchStage()
  stage.attach(computer)
  computer.standInFor(findWishAt, proc (computer: Computer; registers: Registers): int32 =
    var contest = Contest(stage: stage)
    stage.read(contest)
    int32(ord(contest.findWish(registers.readSide, Moment(registers[edx] and 0xFF)))))
  computer.standInFor(findLevelsAt, proc (computer: Computer; registers: Registers): int32 =
    let side = registers.readSide
    var contest = Contest(stage: stage)
    stage.read(contest)
    contest.findDayLevels(side)
    computer.memory.writeDayLevels(side, contest.team(side))
    computer.memory.writeMatch(contest.match)
    computer.memory.writeRandom(contest.random))
