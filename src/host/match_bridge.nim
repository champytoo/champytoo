## The course of a match by the port's rules, in the place of the original's.

import ../sim/[contests, course, match_ratings]
import computer, fixes, live_match, match_names, match_stage, original_match_page, processor,
       stand_ins

const
  playCourseAt = 0x5422C'u32
  rateAt = 0x1E6B0'u32

func mistakes(kept: set[Bug]): set[OldMistake] =
  if wrongFouler in kept: result.incl OldMistake.foulsForOther
  if Bug.hushedCrowd in kept: result.incl OldMistake.hushedCrowd

proc playMatches*(computer: Computer; keptBugs: set[Bug]) =
  ## Take over the course of every match from now on, and the ratings of its players.
  let stage = Watched()
  stage.attach(computer)
  computer.standInFor(playCourseAt, proc (computer: Computer; registers: Registers): int32 =
    var contest = Contest(stage: stage, mistakes: keptBugs.mistakes)
    stage.read(contest)
    if contest.isShown: contest.rememberIn(computer)
    contest.playMatch
    stage.write(contest))
  computer.standInFor(rateAt, proc (computer: Computer; registers: Registers): int32 =
    var contest = Contest(stage: stage)
    stage.read(contest)
    contest.rateEverybody(isFinal = (registers[eax] and 0xFF) != 0)
    computer.memory.writeMatch(contest.match)
    computer.writeNameNumbers(contest))
