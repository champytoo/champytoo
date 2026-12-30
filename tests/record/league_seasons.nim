## The original plays seasons with the leagues of other countries, as `season` does with the
## English.
##
##     tools/bin/nim c -r tests/record/league_seasons.nim italy spain france
##
## Each game goes by itself, without a human manager, and takes some ten minutes. There are
## snapshots of a few days in `work/states/nim/seasons`, where tests look for them.

import std/[monotimes, os, strutils, times]
import helpers/[player, states]
import host/original
import ui/menus
import sim/games except Player

type Stop = object
  ## A day to keep, up to its first moment.
  name: string
  days: int ## after the one before

const
  newGameControl = 0
  stops = [Stop(name: "1997-08", days: 16), Stop(name: "1997-12", days: 122),
           Stop(name: "1998-05", days: 151), Stop(name: "1998-06", days: 31),
           Stop(name: "1998-07", days: 30), Stop(name: "1998-07-16", days: 15),
           Stop(name: "1998-08", days: 16)]

proc begin(leagues: set[Country]): Player =
  ## Begin a game that waits for nobody. The word is that for a game with the English league, but
  ## the leagues are chosen on the page.
  result = newPlayer(OriginalOptions(arguments: "eng", takesShortcuts: true, showsOwnPages: false))
  result.start
  result.press(newGameControl)
  for number, country in leaguesInOrder:
    if country in leagues: result.press(number)
  result.press(doneControl)

proc record(leagues: set[Country]) =
  ## Play what is not recorded yet.
  let folder = leagues.seasonsFolder
  var player: Player
  if fileExists(folder / firstDay): player = restoreFrom(folder / firstDay, seasonOptions)
  else:
    player = begin(leagues)
    player.save(folder / firstDay)
  var last = firstDay
  for stop in stops:
    let start = getMonoTime()
    if not fileExists(folder / stop.name):
      if player == nil: player = restoreFrom(folder / last, seasonOptions)
      player.playDays(stop.days)
      player.save(folder / stop.name)
      echo stop.name, ": ", (getMonoTime() - start).inSeconds, " s"
    else:
      if player != nil: player.close
      player = nil
    last = stop.name
  if player != nil: player.close

var leagues: set[Country]
for word in commandLineParams(): leagues.incl parseEnum[Country](word)
record(leagues)
