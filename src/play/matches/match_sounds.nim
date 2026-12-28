## What the player hears of a match that they watch, if they want to: the crowd, the referee, and
## somebody who comments on it. As in version 96/97, that only goes with the normal speed.

import std/[options, times]
import ../../io/sound_files
import ../../sim/matches/contests
import ../../ui/[comments, display, sounds]
import ../../world/game_store

type MatchSounds* = ref object
  display: Display
  store: GameStore ## knows where the recordings are
  recordings: Recordings
  folder: string ## which they are from
  chance: Random ## takes one of several; nothing else depends on it
  teams: array[MatchSide, seq[string]] ## the files with their names
  lastNumber: Option[int] ## of the comments that were spoken
  speechEnds: Duration ## by the clock of the display

proc newMatchSounds*(display: Display; store: GameStore): MatchSounds =
  MatchSounds(display: display, store: store)

proc wants(sounds: MatchSounds; preference: Preference): bool =
  sounds != nil and sounds.recordings != nil and preference in sounds.display.preferences

proc open(sounds: MatchSounds) =
  ## Get the recordings ready, if the player wants to hear anything.
  if sounds.display.preferences * {spokenComments, crowdSounds} == {}: return
  if sounds.recordings != nil and sounds.folder == sounds.store.soundFolder: return
  let folder = sounds.store.soundFolder
  sounds.folder = folder
  sounds.recordings = openRecordings(folder)

proc beginMatch*(sounds: MatchSounds; contest: Contest) =
  if sounds == nil: return
  sounds.open
  if sounds.recordings == nil: return
  sounds.chance = contest.random
  sounds.lastNumber = none(int)
  sounds.speechEnds = DurationZero
  for side in MatchSide:
    sounds.teams[side] = sounds.recordings.filesOfTeam([contest.clubOf(side).longName,
                                                        contest.clubOf(side).shortName])

proc play(sounds: MatchSounds; kind: SoundKind; noise: Noise) =
  let recording = sounds.recordings.noise(noise)
  if recording != "": sounds.display.play(Sound(kind: kind, recording: recording))

proc beginCrowd*(sounds: MatchSounds) =
  if sounds.wants(crowdSounds): sounds.play(crowdBegins, crowdNoise)

proc endMatch*(sounds: MatchSounds) =
  if sounds != nil and sounds.recordings != nil: sounds.display.play(Sound(kind: allEnds))

proc makeNoise*(sounds: MatchSounds; comment: Comment) =
  ## Let the crowd and the referee be heard with a comment. The blinking of a goal does so again and
  ## again, and thus gets the loudest cheers.
  if not sounds.wants(crowdSounds) or sounds.display.matchSpeed != normalSpeed: return
  for noise in noisesOn(comment.number): sounds.play(noiseBegins, noise)

proc speak*(sounds: MatchSounds; comment: Comment) =
  ## Say a comment. The same one is not said twice in a row.
  if not sounds.wants(spokenComments) or sounds.display.matchSpeed != normalSpeed or
      sounds.lastNumber == some(comment.number): return
  sounds.lastNumber = some(comment.number)
  let teams = if comment.side.isSome: sounds.teams[comment.side.get] else: @[]
  let speeches = sounds.recordings.speechesOn(comment.number, hasName = teams.len > 0)
  if speeches.len == 0: return
  let speech = speeches[sounds.chance.below(speeches.len)]
  let team = if teams.len > 0: teams[sounds.chance.below(teams.len)] else: ""
  let recording = sounds.recordings.read(speech, team)
  sounds.display.play(Sound(kind: speechBegins, recording: recording))
  sounds.speechEnds = sounds.display.time + recording.lengthOfSpeech

proc restOfSpeech*(sounds: MatchSounds): Duration =
  ## How long somebody goes on speaking.
  if sounds.wants(spokenComments): max(sounds.speechEnds - sounds.display.time, DurationZero)
  else: DurationZero

proc endSpeech*(sounds: MatchSounds) =
  ## The match goes faster than anybody can speak.
  if sounds.restOfSpeech == DurationZero: return
  sounds.speechEnds = DurationZero
  sounds.display.play(Sound(kind: speechEnds))
