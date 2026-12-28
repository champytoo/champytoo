## Going through days, months and the end of a season, in the original and the port.

import std/options
import host/computer
import original_saves/[addresses, fact_reader, original_memory]
import sim/calendar
import days, match_days, pairs, player, states, walks

const
  closeBooks = 0x48690'u32
  endOfBooks = 0x488A8'u32
  careerCountAt = 0xA3AF32'u32.listed
  fewCareers = 10'i16

func countCareers*(player: Player): int16 =
  player.computer.memory.read(careerCountAt, int16)

proc closeFewCareers*(player: Player; all: int16) =
  ## Let only a few careers go through the end of a season. The others are closed in the same way,
  ## but slowly in the original.
  player.computer.onReaching(closeBooks, proc (computer: Computer) =
    computer.memory.write(careerCountAt, fewCareers))
  player.computer.onReaching(endOfBooks, proc (computer: Computer) =
    computer.memory.write(careerCountAt, all))

proc goOn(pair: Pair; number: int) =
  ## Leave a page or menu.
  let control = if pair.original.controlNumbers == mainMenuControls: goOnControl
                elif pair.original.has(doneControl): doneControl
                else: pair.original.controlNumbers[^1]
  pair.press(control, "click " & $number)

proc getReady(pair: Pair) =
  pair.clearUnknowns
  for player in [pair.original, pair.port]:
    player.closeFewCareers(player.countCareers)
    player.computer.clearLeftovers

proc goThroughDays*(pair: Pair; clicks: int) =
  ## Leave so many pages and menus.
  pair.getReady
  for number in 1 .. clicks: pair.goOn(number)

proc goToDay*(pair: Pair; day: Date) =
  ## Leave each page and menu until it is that day.
  const mostClicks = 60
  pair.getReady
  for number in 1 .. mostClicks:
    if pair.original.computer.memory.readToday.get >= day: return
    pair.goOn(number)
  raise newException(Mismatch, "this day does not come")

proc leadArsenal*(memory: OriginalMemory) = memory.appoint(arsenal, 0)
