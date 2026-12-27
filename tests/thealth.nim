## How the port lets days go by for the health of the players, against the original's way.

import std/[options, os, random]
import host/[computer, guest_memory, layout, live_game, processor]
import sim/[games, injuries]
import forgotten, pairs, states, suites
from player import computer

const
  passDays = 0x62984'u32
  playersBegun = 0x629A3'u32 ## in its loop over them
  playersDone = 0x652E1'u32
  dayAt = 0xA4496C'u32.listed
  monthAt = 0xA4496E'u32.listed
  weekdayAt = 0xA44970'u32.listed
  weekdays = 0x8BC5D0'u32.listed ## of each date
  playersAt = 0x1F3DE0'u32.listed
  playerSize = 0x168
  daysPerMonth = 28
  readOn = 99 ## the control of a page of news
  mostPages = 60

proc varyPlayers(memory: GuestMemory) =
  ## Many are hurt or ill, some of them for good, and many will hurt themselves.
  var random = initRand(21)
  for id, original in memory.readGame.players:
    var player = original
    player.fitness = random.rand(60 .. 100)
    player.condition = random.rand(8000 .. 10000)
    player.attributes[injuryProneness] = random.rand(1 .. 100)
    player.nationalSeason.games = random.rand(3)
    if random.rand(5) == 0:
      let last = if random.rand(1) == 0: foodPoisoning else: high(Injury)
      player.injury = random.rand(cold .. last)
      player.daysInjured = random.rand(1 .. 4)
      player.isInjuryKnown = random.rand(20) > 0
      player.endsCareer = random.rand(4) == 0
      player.attributes[determination] = random.rand(1 .. 20)
    memory.writePlayer(id, player)

proc setDay(memory: GuestMemory; day: int) =
  ## Go to another day of the same month.
  let place = weekdays + uint32(day * 13 + int(memory.read(monthAt, uint8)))
  memory.write(dayAt, uint8(day))
  memory.write(weekdayAt, memory.read(place, uint8))

proc passDay(pair: Pair; where: string) =
  ## With all the news that it brings, and what the original still does itself.
  var answer = pair.begin(passDays, noRegisters, where)
  var pages = 0
  while answer.isNone and pages < mostPages:
    inc pages
    answer = pair.press(readOn, where & ", page " & $pages)
  check answer.isSome
  # In the end most of them are as fit as can be, whatever happened before.
  let count = pair.port.computer.memory.countPlayers
  if not pair.isSame(playersAt, count * playerSize):
    raise newException(Mismatch, where & ": other players")

proc newDayPair(path: string): Pair =
  result = newPair(path, varyPlayers)
  result.ignoresAnswers = true
  result.setForgotten

proc compareMonth(path: string) =
  let pair = newDayPair(path)
  for day in 1 .. daysPerMonth:
    for player in [pair.original, pair.port]: player.computer.memory.setDay(day)
    pair.passDay("day " & $day)
  pair.compareEverything

proc findState(month: string): string =
  let path = seasonFolder / month
  if fileExists(path): path else: matchDay.makePath

suite "days for the health of the players":
  test "are the original's in the summer":
    compareMonth(mainMenu.makePath)
  test "are the original's in the middle of a season":
    compareMonth(findState("1998-02"))
  test "are the original's while national teams play":
    compareMonth(findState("1998-06"))
  test "let two players change places as in the original":
    let pair = newDayPair(mainMenu.makePath)
    for player in [pair.original, pair.port]:
      player.computer.onReaching(playersBegun, proc (computer: Computer) =
        computer.processor[eip] = playersDone.listed)
    for time in 1 .. 1500: pair.passDay("time " & $time)
    pair.compareEverything
