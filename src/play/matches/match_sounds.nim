## What the player hears of a match that they watch, if they want to: the crowd, the referee, and
## somebody who comments on it. As in version 96/97, that only goes with the normal speed.

import std/[options, os, times]
import ../../io/sound_files
import ../../sim/matches/contests
import ../../ui/[comments, display, sounds]
import ../../world/game_store

type MatchSounds* = ref object
  display: Display
  store: GameStore ## knows where the recordings are
  folder: string ## where they are; the player can delete it at any time
  comments: string ## the name of those that the player wanted then
  recordings: Recordings
  chance: Random ## takes one of several; nothing else depends on it
  teams: array[MatchSide, seq[string]] ## the files with their names
  lastNumber: Option[int] ## of the comments that were spoken
  trail: seq[int] ## the numbers of the comments on what goes on at the moment
  quietMinutes: int ## since the last comment
  speechEnds: Duration ## by the clock of the display

proc newMatchSounds*(display: Display; store: GameStore): MatchSounds =
  MatchSounds(display: display, store: store)

proc hasCrowd(sounds: MatchSounds): bool =
  ## Does the player hear the crowd?
  sounds != nil and sounds.recordings != nil and
    crowdSounds in sounds.display.settings.preferences

proc hasCommentary(sounds: MatchSounds): bool =
  sounds != nil and sounds.recordings != nil and
    sounds.display.settings.commentary != noCommentary

proc open(sounds: MatchSounds) =
  ## Get the recordings ready, if the player wants to hear anything.
  let settings = sounds.display.settings
  if crowdSounds notin settings.preferences and settings.commentary == noCommentary: return
  if sounds.recordings != nil and dirExists(sounds.folder) and
      sounds.comments == settings.comments: return
  let folder = sounds.store.findRecordings
  (sounds.folder, sounds.recordings) = (folder, openRecordings(folder))
  sounds.comments = settings.comments

proc beginMatch*(sounds: MatchSounds; contest: Contest) =
  if sounds == nil: return
  sounds.open
  if sounds.recordings == nil: return
  sounds.chance = contest.random
  sounds.lastNumber = none(int)
  sounds.trail.setLen(0)
  sounds.quietMinutes = 0
  sounds.speechEnds = DurationZero
  for side in MatchSide:
    sounds.teams[side] = sounds.recordings.filesOfTeam([contest.clubOf(side).longName,
                                                        contest.clubOf(side).shortName])

proc play(sounds: MatchSounds; kind: SoundKind; noise: Noise) =
  let recording = sounds.recordings.noise(noise)
  if recording != "": sounds.display.play(Sound(kind: kind, recording: recording))

proc beginCrowd*(sounds: MatchSounds) =
  ## A part of the match begins. As in version 96/97, the murmur ends with it.
  if sounds.hasCrowd: sounds.play(crowdBegins, crowdNoise)

proc fallSilent*(sounds: MatchSounds) =
  ## A part of the match is over, or somebody has left it.
  if sounds != nil and sounds.recordings != nil: sounds.display.play(Sound(kind: allEnds))

proc makeNoise*(sounds: MatchSounds; comment: Comment) =
  ## Let the crowd and the referee be heard with a comment. The blinking of a goal does so again and
  ## again, and thus gets the loudest cheers.
  if not sounds.hasCrowd or sounds.display.settings.matchSpeed != normalSpeed: return
  for noise in comment.noisesOn: sounds.play(noiseBegins, noise)

proc speak(sounds: MatchSounds; trail: sink seq[int]; teams: seq[string]) =
  ## Say something about the last one of these comments. The same one is not said twice in a row.
  if not sounds.hasCommentary or sounds.display.settings.matchSpeed != normalSpeed or
      sounds.lastNumber == some(trail[^1]): return
  sounds.lastNumber = some(trail[^1])
  let withExtras = sounds.display.settings.commentary == extraCommentary
  let speeches = sounds.recordings.speechesOn(trail, hasName = teams.len > 0, withExtras)
  if speeches.len == 0: return
  let speech = speeches[sounds.chance.below(speeches.len)]
  let team = if teams.len > 0: teams[sounds.chance.below(teams.len)] else: ""
  let recording = sounds.recordings.read(speech, team)
  sounds.display.play(Sound(kind: speechBegins, recording: recording))
  sounds.speechEnds = sounds.display.time + recording.lengthOfSpeech

proc speak*(sounds: MatchSounds; comment: Comment) =
  ## Say a comment, if somebody has spoken one that fits.
  if sounds == nil: return
  sounds.quietMinutes = 0
  sounds.trail.add comment.number
  sounds.speak(sounds.trail, if comment.side.isSome: sounds.teams[comment.side.get] else: @[])

proc beginPassage*(sounds: MatchSounds) =
  ## What comes now has nothing to do with what was before.
  if sounds != nil: sounds.trail.setLen(0)

proc passMinute*(sounds: MatchSounds) =
  ## When nothing has happened for long, somebody may say so.
  const longQuiet = 10
  if sounds == nil: return
  inc sounds.quietMinutes
  if sounds.quietMinutes == longQuiet: sounds.speak(@[quietSpell], teams = @[])

proc restOfSpeech*(sounds: MatchSounds): Duration =
  ## How long somebody goes on speaking.
  if sounds.hasCommentary: max(sounds.speechEnds - sounds.display.time, DurationZero)
  else: DurationZero

proc endSpeech*(sounds: MatchSounds) =
  ## The match goes faster than anybody can speak.
  if sounds.restOfSpeech == DurationZero: return
  sounds.speechEnds = DurationZero
  sounds.display.play(Sound(kind: speechEnds))
