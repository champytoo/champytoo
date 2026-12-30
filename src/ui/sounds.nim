## What the game lets the player hear.

import std/times
import ../io/sound_files
export Noise, speechRate

type
  SoundKind* = enum
    crowdBegins ## again and again until all ends
    noiseBegins ## beside whatever else there is to hear
    speechBegins
    speechEnds ## though it may not be over
    allEnds
  Sound* = object
    kind*: SoundKind
    recording*: string ## nothing for the last two

const
  noiseRate* = 11025 ## of the numbers of a noise in a second
  bytesOfSpeech = 2 ## for each number

func lengthOfSpeech*(recording: string): Duration =
  initDuration(milliseconds = recording.len * 1000 div (speechRate * bytesOfSpeech))
