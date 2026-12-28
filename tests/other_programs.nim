## The other programs of the original: the one for 8 megabytes, and version 2.81 of both. They run
## as they are, to save games that the port has to read. The addresses are those of each program.
##
## Version 2.81 is not the one that the port is made from: it is only there if `CM9798_V281` or
## `work/cm9798-v281` is a folder with it.

import std/[os, sequtils, strutils, times]
import host/[clock, computer, disk, original, processor, snapshot]
import mode/game_shelf
import original_saves/[addresses, original_memory, stored_games]
import sim/bugs
import ui/controls
import player, states

type
  Places = object
    ## Where a program has what the tests look at.
    controls, day, random: uint32
    drawRandom, drawText: uint32 ## routines
    forgetful: array[2, uint32] ## routines that use what is left on the stack
  Heard* = ref object
    ## What a program does.
    texts*: seq[string] ## that it writes on pages, in the letters of DOS
    draws*: seq[int] ## of random numbers, each below one of these
  AnyProgram* = object
    ## One of the four, and somebody who plays it.
    format*: SaveFormat
    player*: Player
    heard*: Heard

const
  slot* = 1
  (controlSize, controlCount, activeAt) = (22, 150, 10)
  (newGame, english, firstChoice, yes) = (0, 0, 1, 1)
  (managers, holiday, saving, saveNow, stay) = (3, 5, 6, 0, 0)
  restore = 4 ## in the first menu
  playedUntil = (month: 8, day: 11) ## after the first day of the league
  dayStep = initDuration(milliseconds = 100) ## pages stay for a while, so let the time fly
  leftoverSize = 0x200
  indexNames: array[OriginalProgram, string] = ["gamess16.idx", "gamess8.idx"]
  index = "Small" & '\0'.repeat(555) ## of the slots: the first has this name
  allPlaces: array[GameVersion, array[OriginalProgram, Places]] = [
    [Places(controls: 0x8B09F4, day: 0x94C382, random: 0xF62E4, drawRandom: 0x1DC14,
            drawText: 0x1A5D8, forgetful: [0x88398'u32, 0x486CC]),
     Places(controls: 0x2F6338, day: 0x4B1D5A, random: 0xF62E0, drawRandom: 0x1DC14,
            drawText: 0x1A5D8, forgetful: [0x87C5C'u32, 0x486CC])],
    [Places(controls: 0xA0606C, day: 0xA4496C, random: 0xF6ED8, drawRandom: 0x1E3C8,
            drawText: 0x1A68C, forgetful: [0x8A9A0'u32, 0x49138]),
     Places(controls: 0x49FE78, day: 0x5273E8, random: 0xF6ED4, drawRandom: 0x1E3D8,
            drawText: 0x1A69C, forgetful: [0x8D2F8'u32, 0x49EC8])]]

let oldFolder = getEnv("CM9798_V281", stateFolder.parentDir.parentDir / "cm9798-v281")

func places(program: AnyProgram): Places =
  allPlaces[program.format.version][program.format.program]

proc folderOf(version: GameVersion): string =
  case version
  of version281: oldFolder
  of version293: gameFolder

proc isThere*(format: SaveFormat): bool = dirExists(format.version.folderOf)

proc computer(program: AnyProgram): Computer = program.player.computer

proc clearLeftovers(computer: Computer; places: Places) =
  ## Let what is left on the stack be the same in all, where they use it by mistake.
  for routine in places.forgetful:
    computer.onReaching(routine, proc (computer: Computer) =
      zeroMem(computer.memory.place(computer.processor[esp] - leftoverSize, leftoverSize),
              leftoverSize))

proc listen(computer: Computer; places: Places): Heard =
  ## This has to begin before the program does.
  let heard = Heard()
  computer.onReaching(places.drawText, proc (computer: Computer) =
    heard.texts.add computer.memory.readText(computer.processor[eax]))
  computer.onReaching(places.drawRandom, proc (computer: Computer) =
    heard.draws.add int(computer.processor[eax] and 0xFFFF))
  heard

proc newProgram(format: SaveFormat; writtenFolder = newFolder()): AnyProgram =
  let options = OriginalOptions(showsOwnPages: false, format: format,
                                keptBugs: {Bug.low .. Bug.high})
  result = AnyProgram(format: format,
                      player: newPlayer(options, writtenFolder, format.version.folderOf))
  result.computer.clearLeftovers(result.places)
  result.heard = result.computer.listen(result.places)

proc controls*(program: AnyProgram): seq[Control] =
  ## What can be clicked now.
  let table = program.places.controls.listed
  result = @[]
  for number in 0 ..< controlCount:
    template read(at: int): int =
      int(program.computer.memory.read(table + Address(number * controlSize + at), int16))
    if read(activeAt) != 0:
      result.add Control(number: number, x: read(0), y: read(2), width: read(4), height: read(6))

proc controlNumbers*(program: AnyProgram): seq[int] = program.controls.mapIt(it.number)

proc isInMenu*(program: AnyProgram): bool = program.controlNumbers == mainMenuControls

proc press*(program: AnyProgram; number: int) =
  for control in program.controls:
    if control.number == number:
      let (x, y) = control.middle
      program.player.click(x, y)
      return
  raise newException(ValueError, "no control " & $number)

proc start(program: AnyProgram) =
  ## Up to the first menu. A click leaves the logos, which all these programs show.
  program.player.wait
  program.player.click(320, 240)

proc readToday(program: AnyProgram): tuple[month, day: int] =
  let start = program.places.day.listed
  let monthAt = if program.format.version == version281: 1'u32 else: 2
  template read(at: uint32): int = int(program.computer.memory.read(start + at, uint8))
  (read(monthAt), read(0))

proc setRandom*(program: AnyProgram; state: uint32) =
  ## Let the next numbers be the same as in another program with this state.
  program.computer.memory.write(program.places.random.listed, state)

proc passDay*(program: AnyProgram) =
  ## Let one day pass, or more if nobody can stop on the next.
  let today = program.readToday
  while program.readToday == today or not program.isInMenu:
    program.press(if program.isInMenu: goOnControl else: doneControl)

proc goOn*(program: AnyProgram; draws: int) =
  ## Let days pass until so many random numbers were drawn, or a page waits for an answer.
  let (heard, original) = (program.heard, program.player.original)
  let act = program.computer.onRequest
  program.computer.onRequest = proc (computer: Computer) =
    if heard.draws.len < draws: computer.act
    else: computer.whenAnswered(proc () = original.pause)
  heard[] = Heard()[]
  program.press(goOnControl)
  program.computer.onRequest = act

proc beginGame(program: AnyProgram) =
  ## Become the manager of a club in a new English game, and go on holiday.
  program.start
  for number in [newGame, english, doneControl, firstChoice]: program.press(number)
  program.player.typeText("Small")
  for number in [0, yes]: program.press(number)
  program.player.typeText("Small")
  program.player.typeText("Player")
  while not program.isInMenu: program.press(doneControl)
  for number in [managers, holiday, yes, doneControl]: program.press(number)

proc playOn(program: AnyProgram) =
  ## Let the days pass until some matches of the league are over.
  program.computer.clock.setStep(dayStep)
  while program.readToday < playedUntil or not program.isInMenu:
    program.press(if program.isInMenu: goOnControl else: doneControl)

proc play(format: SaveFormat): AnyProgram =
  ## A game that has gone on for a few weeks. The first time takes some minutes.
  let path = stateFolder / $format.program & "-" & $format.version & "-" & $snapshotVersion
  if not fileExists(path):
    let program = newProgram(format)
    program.beginGame
    program.playOn
    program.player.save(path)
    program.player.close
  result = newProgram(format)
  result.computer.restoreSnapshot(path)

proc saveGame*(program: AnyProgram): string =
  ## A folder with the game as the program saves it now.
  for number in [saving, saveNow, stay]: program.press(number)
  result = newFolder()
  let written = program.computer.disk.writtenFolder
  for name in program.computer.disk.writtenFiles: copyFile(written / name, result / name)

proc saveGame*(format: SaveFormat): string =
  ## A folder with a game that has gone on for a few weeks.
  let program = play(format)
  result = program.saveGame
  program.player.close

proc openGame*(format: SaveFormat; folder: string): AnyProgram =
  ## Go on with the game that is saved in this folder. This changes what is in it.
  writeFile(folder / indexNames[format.program], index)
  # All programs have the same best managers in their first list.
  writeFile(folder / "hiscores.bin", readFile(gameFolder / "HISCORES.BIN"))
  result = newProgram(format, folder)
  result.start
  result.press(restore)
