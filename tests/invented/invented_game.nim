## A whole folder of files for the port to play with that has nothing of the original: its clubs and
## people are made up, all from one number.

import std/os
import sim/random
import made_up_letters, made_up_names, made_up_people, made_up_pictures, made_up_teams,
    made_up_texts

const
  letterSizes = [(2, 9), (3, 10), (4, 12), (5, 14), (6, 17), (9, 17), (9, 17)]
    ## The room above the capitals and their height, as the port expects them.
  photos = 48 ## of which the port takes any

proc writeInventedGame*(folder: string; seed: int) =
  ## Write the files into a folder.
  var maker = NameMaker(random: Random(state: uint32(seed)))
  createDir(folder)
  proc write(name, contents: string) = writeFile(folder / name, contents)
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
  for name in ["SILOGO", "EIDOS"]: write name & ".PCX", makePhoto(20, 30, 90)
  for number in 1 .. photos:
    template drawLight(): int = maker.random.between(30, 130)
    write "GEN_" & $number & ".PCX", makePhoto(drawLight(), drawLight(), drawLight())
  write "PITCH.GFX", makePitch()
