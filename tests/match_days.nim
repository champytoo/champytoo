## Play the matches of real days in the original and in the port, for tests that compare them.

import std/[options, strutils]
import host/[computer, guest_memory, layout, processor]
import sim/[matches, pitch]
import pairs, player

const
  timesOfDay* = @[(0x46C'u32.toListed, 4), (0xA06060'u32, 4)]
    ## Times that a computer notes. The original looks at the clock in every match, the port only if
    ## somebody watches.

  playMatchAt = 0x537B4'u32
  timeRead = 0x1E3C2'u32 ## the end of a routine that tells the time of day
  sameTime = 40000'u32
  dayAt = 0xA4496C'u32.listed
  monthAt = 0xA4496E'u32.listed
  dayIndexAt = 0x1F3AA0'u32
  fixturesAt = 0x97F6A4'u32
  daySize = 0x695
  countAt = 0x693
  fixtureSize = 0xE
  matchesAt = 0x110810'u32.listed
  matchSize = 0x887
  randomAt = 0xF6ED8'u32.listed
  notPlayed = 3
  rulesAt = 0x173382'u32.listed ## for a draw, of each round of each competition
  roundSize = 7'u32
  competitionSize = 0x7D4'u32

  # The original reads some of its notes before it has written them. They are given what the port
  # takes, at places in the stack that count from a register.
  courseBegun = 0x54240'u32
  startNote = 0x66 ## the zone that the ball comes from
  keeperNote = 0x46 ## whether the last opponent was the goalkeeper
  shotBegun = 0x56A12'u32
  blockNote = 8 ## how good the man in the way of a shot is, if there is one
  changeBegun = 0x6FFCD'u32
  placesNote = 0x390 ## the new places of the squad, also of those who have none
  runsNote = 0x370
  lostRowAt = 0xA08166'u32.listed ## the distances from behind the goal, for which there is no list

  clubsAt = 0x585260'u32
  clubSize = 0x5BA
  shirtsAt = 0x121
  squadAt = 0xDA
  squadSizeAt = 0x120
  matchShirtsAt = 0x1F3F43'u32
  playerSize = 0x168

proc noteStart(computer: Computer) =
  ## A match begins as if the ball came from the center spot.
  let notes = computer.processor[ebp]
  computer.memory.write(notes + startNote, uint8(centerSpot))
  computer.memory.write(notes + keeperNote, 0'u8)

proc noteBlock(computer: Computer) =
  ## At a penalty nobody is in the way, but the original draws a number for how good he is.
  computer.memory.write(computer.processor[esp] + blockNote, 0'i32)

proc notePlaces(computer: Computer) =
  ## Whoever goes off keeps his place. It matters if he still has the ball.
  let memory = computer.memory
  let club = (clubsAt + (computer.processor[eax] and 0xFFFF) * clubSize).listed
  for i in 0'u32 ..< uint32(memory.read(club + squadSizeAt, uint8)):
    let id = memory.read(club + squadAt + 2 * i, uint16)
    let shirt = memory.read((matchShirtsAt + uint32(id) * playerSize).listed, uint8)
    let place = club + shirtsAt + 4 * uint32(shirt)
    if shirt == 0: continue
    memory.write(computer.processor[esp] + placesNote + i, memory.read(place + 2, uint8))
    memory.write(computer.processor[esp] + runsNote + i, memory.read(place + 3, uint8))

proc clearUnknowns*(pair: Pair) =
  ## Where the original reads what it does not know, let it know what the port takes. New names
  ## restart the random numbers by the time of day: let it be the same.
  let original = pair.original.computer
  original.onReaching(courseBegun, noteStart)
  original.onReaching(shotBegun, noteBlock)
  original.onReaching(changeBegun, notePlaces)
  for player in [pair.original, pair.port]:
    player.computer.onReaching(timeRead, proc (computer: Computer) =
      computer.processor[eax] = sameTime)
    for zone in Zone(9) .. Zone(16):
      player.computer.memory.write(lostRowAt + uint32(2 * zone), int16(distance(Zone(23), zone)))

func findDay*(memory: GuestMemory; day: int): Address =
  ## Where the matches of a day of this month are, or 0 if there are none.
  let month = int(memory.read(monthAt, uint8))
  let index = memory.read((dayIndexAt + uint32(day * 0x1A + 2 * month)).listed, int16)
  if index < 0: 0'u32 else: (fixturesAt + uint32(int(index) * daySize)).listed

iterator matchesOf*(memory: GuestMemory; day: int): int =
  ## The numbers of the matches of a day that were not played yet.
  let start = memory.findDay(day)
  if start != 0:
    for i in 0 ..< int(memory.read(start + countAt, int16)):
      if (memory.read(start + uint32(i * fixtureSize + 13), uint8) and notPlayed) == 0: yield i

proc setRule(memory: GuestMemory; day, match: int; rule: AfterDraw) =
  ## Let a draw of this match, and of others of its round, be decided in this way.
  let fixture = memory.findDay(day) + uint32(match * fixtureSize)
  let competition = memory.read(fixture, uint8) and 0x7F
  let round = memory.read(fixture + 1, uint8) and 0x7F
  let rounds = rulesAt + uint32(competition) * competitionSize
  memory.write(rounds + uint32(round) * roundSize, uint8(rule))

proc playMatch*(computer: Computer; day, match: int; rule = none(AfterDraw)): Note =
  ## Play a match, whatever day it is, and note how it went.
  let memory = computer.memory
  if rule.isSome: memory.setRule(day, match, rule.get)
  memory.write(dayAt, uint8(day))
  computer.call(playMatchAt, {eax: match})
  Note(what: "match $1 of day $2".format(match, day),
       result: memory.readBytes(matchesAt + uint32(match * matchSize), matchSize) &
         memory.readBytes(randomAt, 4))
