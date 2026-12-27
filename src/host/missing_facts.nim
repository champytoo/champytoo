## What version 2.81 of the original does not know yet, for a game that it has saved.
##
## Prices never go up there: `older_games.nim` gives them the level of a first season, from which
## they rise with the next ones. The other two are here. Nobody who plays is likely to notice.

import std/[options, tables]
import ../sim/entries
import ../sim/games except Table
import ../sim/[teams, wage_limits]

func namePeoples(game: var Game; entries: seq[TeamEntry]) =
  ## What the people of a country are called, such as "Italian", as in the database of the port.
  ## Clubs have their own name there.
  var peoples: tables.Table[string, string]
  for entry in entries: peoples[entry.team.longName] = entry.team.nationality
  for club in game.clubs.items.mitems:
    club.nationality = peoples.getOrDefault(club.longName, club.longName)

func limitWages(game: var Game) =
  ## The most that each club pays a player: what it can afford, to which version 2.93 comes closer
  ## every day.
  for id in game.clubs.ids:
    if game.isReal(id) and not game.isNational(id):
      game.clubs[id].wageLimit = game.affordableWage(id, table = none(TablePlace))

func addMissingFacts*(game: var Game; entries: seq[TeamEntry]) =
  ## `entries` are the teams of the database.
  game.namePeoples(entries)
  game.limitWages
