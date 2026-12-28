## A match that somebody watches: the port's page about it, and the original's memory behind it.

import std/options
import io/comments_file
import mode/match_show
import sim/[bugs, contests]
import ui/display
import computer, disk, match_stage, original_backstage

type Watched* = ref object of MatchStage
  ## A match that is shown. The memory holds it as it stands before each page about it, and what
  ## that changes counts afterwards.
  show: MatchShow

const fileName = "eng_mtch.txt"

proc newWatched*(computer: Computer; display: Display; kept: set[Bug]): Watched =
  ## Show matches from now on, but with the bugs to be kept.
  let path = computer.disk.findPath(fileName)
  let lines = if path.isSome: readFile(path.get).readComments else: @[]
  result = Watched(show: MatchShow(display: display, backstage: computer.newBackstage,
                                   lines: lines, changesMatch: watchedMatchesDiffer in kept,
                                   leavesTraces: commentTraces in kept, hasOldSpeeds: true))
  result.attach(computer)

template share(stage: Watched; contest: var Contest; work: untyped) =
  ## Do something with the match as it stands now in the memory.
  stage.write(contest)
  work
  stage.read(contest)

method report*(stage: Watched; contest: var Contest; event: Event) =
  var random = contest.random
  if stage.show.changesMatch: # another match may be played meanwhile
    stage.share(contest): stage.show.report(contest, event, random)
  else: stage.show.report(contest, event, random)
  contest.random = random

method beginPart*(stage: Watched; contest: var Contest) =
  if contest.match.period == firstHalf: stage.readNames(contest)
  stage.share(contest): stage.show.beginPart(contest)

method beginPlay*(stage: Watched; contest: var Contest) = stage.show.beginPlay(contest.match)

method beginPassage*(stage: Watched; contest: var Contest; isSetPiece: bool) =
  stage.show.beginPassage(isSetPiece)

method notePressure*(stage: Watched; contest: var Contest; side: MatchSide) =
  stage.show.notePressure(contest.match, side)

method beginMinute*(stage: Watched; contest: var Contest) = stage.show.beginMinute(contest.match)

method noteIncident*(stage: Watched; contest: var Contest) =
  stage.share(contest): stage.show.noteIncident

method wait*(stage: Watched; contest: var Contest; passage: int) =
  ## Somebody may save the game meanwhile.
  stage.share(contest): stage.show.wait(contest.match, passage)

method takeBreak*(stage: Watched; contest: var Contest) =
  stage.share(contest): stage.show.takeBreak(contest.match)

method askForChange*(stage: Watched; contest: var Contest; side: MatchSide) =
  stage.share(contest): stage.show.askForChange(side)

method askForPenaltyTakers*(stage: Watched; contest: var Contest; side: MatchSide) =
  stage.share(contest): stage.show.askForPenaltyTakers(contest.match, side)

method beginShootout*(stage: Watched; contest: var Contest) =
  stage.share(contest): stage.show.beginShootout
