## A whole folder of files for the port to play with that has nothing of the original: its clubs and
## people are made up, all from one number.

import std/[os, strutils]
import sim/random
import made_up_letters, made_up_names, made_up_people, made_up_pictures, made_up_teams,
    made_up_texts

const
  letterSizes = [(2, 9), (3, 10), (4, 12), (5, 14), (6, 17), (9, 17), (9, 17)]
    ## The room above the capitals and their height, as the port expects them.
  photos = {1 .. 48} - {43}
    ## The game takes any, and does without one that is missing.
  summerPhotos = 49 ## for the months of a tournament
  noteFile = "INVENTED.TXT"

type FileMark = distinct uint32 ## a small number that stands for all that is in the files

func mix(mark: var FileMark; text: string) =
  for letter in text: mark = FileMark((uint32(mark) xor uint32(ord(letter))) * 0x01000193'u32)

proc isInvented*(folder: string): bool = fileExists(folder / noteFile)

proc readNote*(folder: string): string =
  ## Which invented game a folder has, or "" if it has another game. No two are called the same,
  ## neither those from two numbers nor those of two versions of this program.
  if folder.isInvented: readFile(folder / noteFile) else: ""

proc writeInventedGame*(folder: string; seed: int) =
  ## Write the files into a folder.
  var maker = NameMaker(random: Random(state: uint32(seed)))
  var mark: FileMark
  createDir(folder)
  template write(name, contents: string) =
    let text = contents
    mark.mix(name & text)
    writeFile(folder / name, text)
  let teams = maker.makeTeams
  let players = maker.makePlayers(teams)
  write "TMDATA.DB1", teams.toDatabase(maker.random)
  write "PLAYERS.DB1", players.toDatabase(maker.random)
  write "MGDATA.DB1", maker.makeManagers(teams)
  write "EXNMES.TXT", maker.makeExtraNames(teams)
  write "PLHIST98.BIN", players.makeCareers(maker.random)
  write "HISCORES.BIN", maker.makeHall(teams)
  write "ENG_MTCH.TXT", makeComments()
  for number, (rise, capital) in letterSizes:
    write "MY" & $(number + 1) & ".FNT", makeFont(rise, capital)
  template drawLight(): int = maker.random.between(30, 130)
  for name in ["SILOGO", "EIDOS"]: write name & ".PCX", makePhoto(20, 30, 90)
  for number in photos:
    write "GEN_" & $number & ".PCX", makePhoto(drawLight(), drawLight(), drawLight())
  let summerPhoto = makePhoto(drawLight(), drawLight(), drawLight())
  for number in 1 .. summerPhotos: write "INT_" & $number & ".PCX", summerPhoto
  write "PITCH.GFX", makePitch()
  write noteFile, "The clubs and people of this game are made up, from the number " & $seed &
    ". The mark of these files is " & uint32(mark).toHex & "."
