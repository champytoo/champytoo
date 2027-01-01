## Show a match while it is played: what happens, and the comments on it, as fast as wanted.

import std/[options, sequtils, sets, strutils, sugar, tables, times]
import ../../io/[comments_file, game_files, official_texts, sound_files]
import ../../sim/matches/[contests, course, matches]
import ../../ui/[comments, display, languages, page_parts, running_match]
import ../../world/[guests, worlds]
import ../teams/team_pages
import match_report, match_sounds, tactics

# --- Comment lines ---
# All that can be said about a match.

const
  ownLines = ownCommentary.readComments
  ownTexts = ownLines.mapIt(it.text)

proc translateOwnLines(): seq[CommentLine] =
  result = ownLines
  for line in result.mitems: line.text = line.text.trOneOf(ownTexts)

proc readLines*(official: ReadOfficial): seq[CommentLine] =
  ## The comments in the files of the game. If those are English, another language has the program's
  ## own ones instead, if somebody has translated them. The program's own ones also say what English
  ## files have no words for: the versions before 97/98 did not tell as much. Files in another
  ## language then say what comes closest to it, or nothing. What 97/98 calls a stunning or emphatic
  ## goal was a plain one before.
  let commentary = official(commentaryFile)
  let isEnglish = commentary.guessLanguage == english
  if isEnglish and isTranslated():
    let translated = translateOwnLines()
    if translated != ownLines: return translated
  result = commentary.readComments
  let known = result.mapIt(it.number).toHashSet
  for number, older in olderNumbers:
    if number notin known and (older == plainGoal or not isEnglish):
      result.add result.filterIt(it.number == older).mapIt(it.dup(number = number))
  if isEnglish:
    let told = result.mapIt(it.number).toHashSet
    result.add ownLines.filterIt(it.number notin told)

# --- Match show ---
# The match goes the same way when nobody watches, unless `changesMatch` is set.

type
  Telling = enum
    ## What becomes of the next comment.
    waits ## it is shown only if something comes of the passage
    tells ## it is shown now, behind those that have waited
    waitsAgain ## as at first, but there is one on the page
  Said = tuple[comment: Comment, line: CommentLine]
  MatchShow* = ref object
    display*: Display
    pages*: TeamPages
    lines*: seq[CommentLine] ## all that can be said
    changesMatch*: bool
      ## Do the comments take their random numbers from the match, and are others played meanwhile?
    playNext*: proc () {.gcsafe.}
      ## Plays another match of today that nobody watches, if there is one left.
    leavesTraces*: bool ## of comments that are over
    hasOldSpeeds*: bool
      ## Are there only the two speeds of the original, whose page does not say which one it is?
      ## Each part of a match then begins at the normal one.
    sounds*: MatchSounds
    chance: Random ## for the comments
    waiting: seq[Said]
    telling: Telling
    pressure: Pressure
    passage: int ## of the minute
    minuteBegun: Duration
    isNewPart: bool
    isInterrupted: bool ## A key was pressed that stops the match after the passage.
    noteEnds: Option[Duration] ## until when the page says how fast the match goes

const
  passageTime = initDuration(milliseconds = 150)
  partTime = initDuration(milliseconds = 1200) ## of a comment in several parts
  pauses: array[Pause, Duration] = [
    shortPause: initDuration(milliseconds = 600), pause: initDuration(milliseconds = 1200),
    longPause: initDuration(milliseconds = 2400)]
  oldSpeedUp = 3 ## The space bar made the original so many times as fast.
  blinks: array[MatchSpeed, int] = [30, 22, 14, 8] ## of a goal
  oldBlinks = 30 ## The original blinks as long when it is fast.
  blinkTime = initDuration(milliseconds = 107)
    ## The original waits for 60, but by the clock of DOS, which only moved every 55: so most blinks
    ## took two of its steps. The other times are so long that it makes no difference.
  noteTime = initDuration(milliseconds = 1500)
  mostNames = 9 ## in one line
  movedPressures = 20 ## the others stay for the whole match

proc drawAll(show: MatchShow; isKickOff = false) =
  ## Show the page as the match stands now.
  let world = show.pages.world
  show.pages.ratePlayers
  let report = show.pages.readReport
  let home = report.match.teams[homeSide].club.get
  template lettering: untyped = show.display.lettering
  let page = world.withTeam(home, runningPage(lettering, world.game, report, show.pressure,
                                              isKickOff, show.leavesTraces))
  show.display.show(page)
  show.noteEnds = none(Duration)
  if isKickOff:
    while show.display.ask != doneTarget: show.display.show(page) # after the page of a player
    show.display.change(world.withTeam(home, playPage(lettering, world.game, report.match)))
  show.display.finish

proc speedUp(show: MatchShow): int =
  ## How many times as fast as usual the match goes.
  if show.hasOldSpeeds and show.display.settings.matchSpeed != normalSpeed: oldSpeedUp
  else: speedUps[show.display.settings.matchSpeed]

proc hurry(show: MatchShow; time: Duration): Duration = time div show.speedUp
  ## How long it takes at the speed of now.

proc noteSpeed(show: MatchShow) =
  ## Say for a moment how fast the match goes.
  show.display.change(speedPage(show.display.lettering, show.display.settings.matchSpeed,
                                isOverOther = show.noteEnds.isSome))
  show.noteEnds = some(show.display.time + noteTime)

proc endNote(show: MatchShow) =
  if show.noteEnds.isNone or show.display.time < show.noteEnds.get: return
  show.display.change(withoutSpeed(show.display.lettering))
  show.noteEnds = none(Duration)

func findSpeed(show: MatchShow; key: char): Option[MatchSpeed] =
  ## How fast the match is to go after a key, if that is what the key is for.
  let speed = show.display.settings.matchSpeed
  if show.hasOldSpeeds:
    return if key != ' ': none(MatchSpeed)
           else: some(if speed == normalSpeed: fastSpeed else: normalSpeed)
  case key
  of ' ': some(speed.turned(1))
  of fasterCharacter: some(speed.faster)
  of slowerCharacter: some(speed.slower)
  else: none(MatchSpeed)

proc change(show: MatchShow; speed: MatchSpeed) =
  ## Let the match go as fast as that from now on.
  if speed == show.display.settings.matchSpeed: return
  show.display.settings.matchSpeed = speed
  if show.hasOldSpeeds: return
  # If the match goes slower now, it does not have to wait for the passages that are over.
  show.minuteBegun = min(show.minuteBegun,
                         show.display.time - show.hurry(show.passage * passageTime))
  show.sounds.endSpeech

proc take(show: MatchShow; key: Option[char]) =
  ## Some keys change the speed, and any other one stops the match.
  if key.isNone: return
  let speed = show.findSpeed(key.get)
  if speed.isNone:
    show.isInterrupted = true
    return
  show.change(speed.get)
  if not show.hasOldSpeeds: show.noteSpeed

proc letPass(show: MatchShow; time: Duration) =
  ## Let some time of the match go by. If its speed changes, the rest of it goes at the new one.
  var rest = time
  while rest > DurationZero:
    let speedUp = show.speedUp
    let ending = show.hurry(rest)
    var patience = ending
    if show.noteEnds.isSome:
      patience = min(patience, max(show.noteEnds.get - show.display.time, DurationZero))
    let isLast = patience == ending
    let (key, passed) = show.display.findKeyWithin(patience)
    rest = if isLast and key.isNone: DurationZero else: rest - passed * speedUp
    show.take(key)
    show.endNote

func compose(line: CommentLine; names: seq[string]): string =
  ## Put the names into a line.
  result = line.text
  for i in 1 .. mostNames:
    result = result.replace("{" & $i & "}", if i <= names.len: names[i - 1] else: "")

proc playAnother(show: MatchShow; ofMatch: var Random) =
  ## Play a match that nobody watches. This one goes on with the luck that it leaves.
  let world = show.pages.world
  world.random = ofMatch
  show.playNext()
  ofMatch = world.random

proc wait(show: MatchShow; time: Duration; ofMatch: var Random; isShort = false) =
  ## Leave a comment on the page. The original plays another match meanwhile if there is time.
  let isUnhurried = show.display.settings.matchSpeed == normalSpeed
  if show.changesMatch and isUnhurried and not isShort: show.playAnother(ofMatch)
  show.letPass(time)

proc letBlink(show: MatchShow) =
  ## Leave a goal as it is for one blink. The speed can change meanwhile.
  if show.hasOldSpeeds:
    show.display.letPass(blinkTime)
    return
  var rest = blinkTime
  while rest > DurationZero:
    let (key, passed) = show.display.findKeyWithin(rest)
    rest = if key.isNone: DurationZero else: rest - passed
    show.take(key)
    show.endNote

proc blink(show: MatchShow; draw: proc (voice: Voice) {.gcsafe.}) =
  ## Let a goal blink. If the speed changes, it is over so much sooner or later.
  var count = 0
  while count < (if show.hasOldSpeeds: oldBlinks else: blinks[show.display.settings.matchSpeed]):
    draw(if count mod 2 == 1: loudInverted else: loud)
    show.letBlink
    inc count
  draw(loud)

proc tell(show: MatchShow; match: Match; said: Said; ofMatch: var Random) =
  ## Show a comment, one part after the other. Goals blink.
  let text = said.line.compose(said.comment.names)
  let parts = text.split(partMark)
  show.sounds.speak(said.comment)
  proc draw(part: string; voice: Voice) =
    show.sounds.makeNoise(said.comment)
    show.display.change(commentPage(show.display.lettering, match, said.comment, part, voice))
  for i, part in parts:
    if said.comment.number in goalComments and i in said.line.goalParts:
      show.blink(proc (voice: Voice) = draw(part, voice))
    else: draw(part, normal)
    if i < parts.high: show.wait(partTime, ofMatch)
  show.wait(pauses[said.line.pause], ofMatch, isShort = said.line.pause == shortPause)
  show.letPass(show.sounds.restOfSpeech)

func choose(lines: seq[CommentLine]; comment: Comment; chance: var Random): Option[CommentLine] =
  ## One of the lines for a comment. Like the original it takes any line until one fits, and says
  ## nothing if it had no luck for very long. The match can go on with the numbers drawn here.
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

proc beginPart*(show: MatchShow; match: Match; luck: Random) =
  if match.period == firstHalf: # nothing is left of the match before
    show.chance = luck
    show.isInterrupted = false
    if show.hasOldSpeeds: show.display.settings.matchSpeed = normalSpeed
    show.telling = waits
    show.waiting.setLen(0)
  for i, side in show.pressure.mpairs: side = if i mod 2 == 0: homeSide else: awaySide
  show.drawAll(isKickOff = true)

proc beginPlay*(show: MatchShow; match: Match) =
  show.isNewPart = true
  show.sounds.beginCrowd
  show.display.change(clockPage(show.display.lettering, match))
  show.display.change(pressurePage(show.display.lettering, match, show.pressure))

proc beginPassage*(show: MatchShow; isSetPiece: bool) =
  if show.isNewPart:
    show.passage = 0
    if show.hasOldSpeeds: show.display.settings.matchSpeed = normalSpeed
  show.isNewPart = false
  if show.passage == 0: show.minuteBegun = show.display.time
  if isSetPiece: return
  show.sounds.beginPassage
  show.waiting.setLen(0)
  if show.telling != waits:
    show.telling = waits
    show.display.change(withoutComment(show.display.lettering))

proc notePressure*(show: MatchShow; match: Match; side: MatchSide) =
  for i in countdown(movedPressures - 1, 1): show.pressure[i] = show.pressure[i - 1]
  show.pressure[0] = side
  show.display.change(pressurePage(show.display.lettering, match, show.pressure))

proc beginMinute*(show: MatchShow; match: Match) =
  show.sounds.passMinute
  show.display.change(clockPage(show.display.lettering, match))

proc noteIncident*(show: MatchShow) = show.drawAll

proc beginShootout*(show: MatchShow) = show.drawAll(isKickOff = true)

proc showStop(show: MatchShow; title: string) =
  ## Show the ratings and all else about the match until somebody wants to go on.
  show.pages.ratePlayers
  show.pages.showMatch(title)

proc isStopped(show: MatchShow): bool =
  ## Wait until the passage has taken its time. Returns whether somebody stops the match.
  show.take(show.display.pressedKey)
  while true:
    if show.display.isPressed or show.isInterrupted:
      show.isInterrupted = false
      return true
    show.endNote
    let time = show.hurry((show.passage + 1) * passageTime)
    if show.display.time - show.minuteBegun >= time: break
  false

proc wait*(show: MatchShow; match: Match; passage: int) =
  ## A passage is over. Somebody can stop the match now to look at it or to change a team.
  show.passage = passage
  if show.isStopped and show.waiting.len == 0:
    show.showStop(trCount(match.minute, "{count} min", "{count} mins"))
    show.drawAll
  show.passage = (passage + 1) mod passagesInMinute

proc takeBreak*(show: MatchShow; match: Match) =
  show.sounds.fallSilent
  show.showStop(case match.period
                of firstHalf: tr"Half Time"
                of secondHalf: tr"Normal Time"
                of firstExtraTime: tr"H/T Extra Time"
                of secondExtraTime, shootout: "")

proc askForChange*(show: MatchShow; side: MatchSide) =
  show.pages.ratePlayers
  show.pages.changeTeam(side)
  show.drawAll

proc askForPenaltyTakers*(show: MatchShow; match: Match; side: MatchSide) =
  show.pages.showTactics(TacticsRequest(team: match.teams[side].club.get, side: side,
                                        isShootout: true))
