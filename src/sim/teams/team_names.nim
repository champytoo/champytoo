## Which team a name means.

import std/[strutils, unicode]
import ../[games, teams]

func startsWith(text, start: string): bool =
  ## Capitals do not matter.
  text.len >= start.len and cmpIgnoreCase(text[0 ..< start.len], start) == 0

func findTeam(game: Game; name: string; isCountry: bool): Option[ClubId] =
  var first = ""
  result = none(ClubId)
  for id, club in game.clubs:
    if club.isNational != isCountry: continue
    for text in [club.shortName, club.longName, club.englishShortName, club.englishLongName]:
      if text.startsWith(name):
        let capitals = text.toUpper
        if result.isNone or capitals < first: (result, first) = (some(id), capitals)

func findTeam*(game: Game; name: string): Option[ClubId] =
  ## The country or else the club that has this name of plain letters, or one that begins so. Of
  ## several it is the first in the alphabet.
  result = game.findTeam(name, isCountry = true)
  if result.isNone: result = game.findTeam(name, isCountry = false)
