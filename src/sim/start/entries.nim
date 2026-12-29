## What the databases say of teams, players and managers, before it is known which of them come into
## a game. There they name each other, as nobody has a number yet.

import std/options
import ../[calendar, games]

type
  Month* = object
    year*, month*: int
  DatabaseSeason* = object
    ## When a game from a database begins.
    first*: int ## the year in which its first season begins
    inFiles*: int
      ## The year that this is in the files. Old programs could only be moved to another season by
      ## counting all years from a later one, so the files can say 2002 for 2026.
  TeamEntry* = object
    team*: Club ## all that is known but what follows
    country*: string
    division*, lastDivision*: string ## by their codes, such as `EPR`
  PlayerEntry* = object
    player*: Player
    country*, club*: string
    joined*, contractEnds*: Option[Month]
  ManagerEntry* = object
    manager*: Manager
    country*, favoriteClub*, club*, nationalTeam*: string
    joinedClub*, joinedNationalTeam*: Option[Month]
    confidence*: int ## of the board, in hundredths
    isPlaying*: bool ## he is one of the players too
  Spell* = object
    ## A season of a past career, or a part of it.
    year*: int ## in which the season began
    club*: string ## empty for the same as before
    isOnLoan*: bool
    games*, goals*: int
  CareerEntry* = object
    ## What a player did before the game begins.
    name*: string ## such as `Shearer,Alan`
    country*: string
    born*: Option[Date]
    caps*, goals*: int ## for his country
    spells*: seq[Spell] ## the earliest first
  NameEntry* = object
    ## A name that people have in a country, for players who are made up.
    country*, firstName*, familyName*: string

const
  usualSeason* = DatabaseSeason(first: 1997, inFiles: 1997)
  possibleSeasons* = 1997 .. 2090 ## in which a game can begin

func yearsAdded*(season: DatabaseSeason): int = season.first - season.inFiles
  ## What makes a year of the files a real one.
