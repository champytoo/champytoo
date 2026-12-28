## Show a match while it is played: what happens, and the comments on it, as fast as the player
## likes. The match goes the same way when nobody watches.

import std/[options, strutils, times]
import ../io/comments_file
import ../sim/[contests, course, matches]
import ../ui/[comment_numbers, comments, display, running_match]
import backstage, match_report, tactics

type
  Telling = enum
    ## What becomes of the next comment.
    waits ## it is shown only if something comes of the passage
    tells ## it is shown now, behind those that have waited
    waitsAgain ## as at first, but there is one on the page
  Said = tuple[comment: Comment, line: CommentLine]
  MatchShow* = ref object
    display*: Display
    backstage*: Backstage
    lines*: seq[CommentLine] ## all that can be said
    changesMatch*: bool
      ## Do the comments take their random numbers from the match, and are others played meanwhile?
    leavesTraces*: bool ## of comments that are over
    chance: Random ## for the comments
    waiting: seq[Said]
    telling: Telling
    pressure: Pressure
    passage: int ## of the minute
    minuteBegun: Duration
    isNewPart: bool
    isFast: bool

const
  passageTime = initDuration(milliseconds = 150)
  partTime = initDuration(milliseconds = 1200) ## of a comment in several parts
  pauses: array[Pause, Duration] = [
    shortPause: initDuration(milliseconds = 600), pause: initDuration(milliseconds = 1200),
    longPause: initDuration(milliseconds = 2400)]
  blinks = 30
  blinkTime = initDuration(milliseconds = 107)
    ## The original waits for 60, but by the clock of DOS, which only moved every 55: so most blinks
    ## took two of its steps. The other times are so long that it makes no difference.
  speedUp = 3 ## when somebody has pressed the space bar
  movedPressures = 20 ## the others stay for the whole match
  nameMark = "<T>"
  partMark = '|'
  goalMark = "Goal for"

proc drawAll(show: MatchShow; isKickOff = false) =
  ## Show the page as the match stands now.
  let game = show.backstage.readGame(show.backstage.readMatch.teams[homeSide].club.get)
  show.backstage.ratePlayers
  let report = show.backstage.readReport
  template lettering: untyped = show.display.lettering
  show.display.show(runningPage(lettering, game, report, show.pressure, isKickOff,
                                show.leavesTraces))
  if isKickOff:
    discard show.display.ask
    show.display.change(playPage(lettering, game, report.match))
  show.display.finish

proc speed(show: MatchShow): int = (if show.isFast: speedUp else: 1)

func compose(line: CommentLine; names: seq[string]): string =
  ## Put the names into a line.
  let parts = line.text.split(nameMark)
  result = ""
  for i, part in parts:
    if i > 0 and i <= names.len: result.add names[i - 1]
    result.add part

proc wait(show: MatchShow; time: Duration; ofMatch: var Random; isShort = false) =
  ## Leave a comment on the page. The original plays another match meanwhile if there is time.
  if show.changesMatch and not show.isFast and not isShort: show.backstage.playAnother(ofMatch)
  show.display.letPass(time div show.speed)

proc tell(show: MatchShow; match: Match; said: Said; ofMatch: var Random) =
  ## Show a comment, one part after the other. Goals blink.
  let text = said.line.compose(said.comment.names)
  let parts = text.split(partMark)
  proc draw(part: string; voice: Voice) =
    show.display.change(commentPage(show.display.lettering, match, said.comment, part, voice))
  for i, part in parts:
    if said.comment.number in goalComments and goalMark in part:
      for blink in 0 .. blinks:
        draw(part, if blink mod 2 == 1: loudInverted else: loud)
        if blink < blinks: show.display.letPass(blinkTime)
    else: draw(part, normal)
    if i < parts.high: show.wait(partTime, ofMatch)
  show.wait(pauses[said.line.pause], ofMatch, isShort = said.line.pause == shortPause)

func choose(lines: seq[CommentLine]; comment: Comment; chance: var Random): Option[CommentLine] =
  ## One of the lines for a comment. Like the original it takes any line until one fits, and says
  ## nothing if it had no luck for very long. The match goes on with the numbers that are drawn here.
  const mostTries = 8001
  func fits(line: CommentLine): bool =
    line.number == comment.number and not (comment.isSingle and partMark in line.text)
  if lines.len == 0: return none(CommentLine)
  for _ in 1 .. mostTries:
    let any = lines[chance.below(lines.len)]
    if any.fits: return some(any)
  discard chance.below(lines.len) # whatever this one is
  none(CommentLine)

proc say*(show: MatchShow; match: Match; comment: Option[Comment]; ofMatch: var Random) =
  ## Show a comment if it is time for it, or keep it.
  if comment.isNone: return
  let line = if show.changesMatch: show.lines.choose(comment.get, ofMatch)
             else: show.lines.choose(comment.get, show.chance)
  if line.isNone: return
  show.waiting.add (comment.get, line.get)
  if show.telling == tells:
    for said in show.waiting: show.tell(match, said, ofMatch)
    show.waiting.setLen(0)

func isByNobody*(event: Event): bool = event.shirt < 0
  ## Was nobody near the ball?

func isAnnouncement(event: Event): bool =
  ## Is it something that ends all talk of what was before?
  event.kind in {kickOffEvent, teamChanged, halfEnded, normalTimeEnded, extraHalfEnded, matchEnded,
                 shootoutBegun, wonByAwayGoals, wonByPenalties, wonBySuddenDeath}

func isWorthTelling(event: Event): bool =
  ## Does something come of the passage with this event?
  case event.kind
  of shotTaken, ownGoalNear, playerInjured: true
  of foulCommitted: event.isPenalty or event.isLastMan or event.foul == violence
  of cardShown: event.card != noCard
  else: event.isAnnouncement

proc beginReport*(show: MatchShow; event: Event) =
  if event.isAnnouncement: show.waiting.setLen(0)
  if event.isWorthTelling: show.telling = tells

proc endReport*(show: MatchShow; event: Event) =
  if event.isAnnouncement: show.telling = waitsAgain

proc report*(show: MatchShow; contest: Contest; event: Event; ofMatch: var Random) =
  ## Say something about an event, or note it until something comes of it.
  if event.isByNobody: return
  show.beginReport(event)
  show.say(contest.match, contest.nameTaker(event), ofMatch)
  let comment = if show.changesMatch: contest.commentOn(event, ofMatch)
                else: contest.commentOn(event, show.chance)
  show.say(contest.match, comment, ofMatch)
  show.endReport(event)

proc beginPart*(show: MatchShow; contest: Contest) =
  if contest.match.period == firstHalf: # nothing is left of the match before
    show.chance = contest.random
    show.isFast = false
    show.telling = waits
    show.waiting.setLen(0)
  for i, side in show.pressure.mpairs: side = if i mod 2 == 0: homeSide else: awaySide
  show.drawAll(isKickOff = true)

proc beginPlay*(show: MatchShow; match: Match) =
  show.isNewPart = true
  show.display.change(clockPage(show.display.lettering, match))
  show.display.change(pressurePage(show.display.lettering, match, show.pressure))

proc beginPassage*(show: MatchShow; isSetPiece: bool) =
  if show.isNewPart:
    show.isFast = false
    show.passage = 0
  show.isNewPart = false
  if show.passage == 0: show.minuteBegun = show.display.time
  if isSetPiece: return
  show.waiting.setLen(0)
  if show.telling != waits:
    show.telling = waits
    show.display.change(withoutComment(show.display.lettering))

proc notePressure*(show: MatchShow; match: Match; side: MatchSide) =
  for i in countdown(movedPressures - 1, 1): show.pressure[i] = show.pressure[i - 1]
  show.pressure[0] = side
  show.display.change(pressurePage(show.display.lettering, match, show.pressure))

proc beginMinute*(show: MatchShow; match: Match) =
  show.display.change(clockPage(show.display.lettering, match))

proc noteIncident*(show: MatchShow) = show.drawAll

proc beginShootout*(show: MatchShow) = show.drawAll(isKickOff = true)

proc showStop(show: MatchShow; title: string) =
  ## Show the ratings and all else about the match until somebody wants to go on.
  show.backstage.ratePlayers
  show.backstage.openCurrentReport(title)

proc isStopped(show: MatchShow): bool =
  ## Wait until the passage has taken its time. Returns whether somebody stops the match.
  var key = show.display.pressedKey
  if key == some(' '):
    show.isFast = not show.isFast
    key = none(char)
  while true:
    if show.display.isPressed or key.isSome: return true
    let time = (show.passage + 1) * passageTime div show.speed
    if show.display.time - show.minuteBegun >= time: break
  false

proc wait*(show: MatchShow; match: Match; passage: int) =
  ## A passage is over. Somebody can stop the match now to look at it or to change a team.
  show.passage = passage
  if show.isStopped and show.waiting.len == 0:
    show.showStop($match.minute & " min" & (if match.minute > 1: "s" else: ""))
    show.drawAll
  show.passage = (passage + 1) mod passagesInMinute

proc takeBreak*(show: MatchShow; match: Match) =
  show.showStop(case match.period
                of firstHalf: "Half Time"
                of secondHalf: "Normal Time"
                of firstExtraTime: "H/T Extra Time"
                of secondExtraTime, shootout: "")

proc askForChange*(show: MatchShow; side: MatchSide) =
  show.backstage.ratePlayers
  show.display.changeTeam(show.backstage, side)
  show.drawAll

proc askForPenaltyTakers*(show: MatchShow; match: Match; side: MatchSide) =
  show.display.showTactics(show.backstage, TacticsRequest(team: match.teams[side].club.get,
                                                          side: side, isShootout: true))
