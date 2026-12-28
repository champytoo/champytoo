## What the game lets the player hear.

import std/times
import ../io/sound_files
export Noise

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
  speechRate* = 22050
  bytesOfSpeech* = 2 ## for each number

func lengthOfSpeech*(recording: string): Duration =
  initDuration(milliseconds = recording.len * 1000 div (speechRate * bytesOfSpeech))

func noisesOn*(number: int): seq[Noise] =
  ## What the crowd and the referee do with a comment, by its number, as in version 96/97. Two kinds
  ## of goals are newer than that.
  case number
  of 0 .. 4: @[cheerNoise, shortWhistle]
  of 100 .. 103, 500 .. 505, 600 .. 607, 800 .. 805: @[cheerNoise]
  of 200 .. 203, 650 .. 651, 1000 .. 1005: @[booNoise]
  of 550 .. 552, 700 .. 710: @[gaspNoise]
  of 900 .. 911: @[longWhistle, booNoise]
  of 1300, 1400, 1500, 1600: @[shortWhistle]
  else: @[]
