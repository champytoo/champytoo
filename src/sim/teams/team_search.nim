## Finding a team: by its kind in a list, or by its name.

import std/[strutils, unicode]
import ../[games, teams]

# --- Team kinds ---
# The kinds that teams are sorted into, for choosing one from a list.

type
  TeamKind* = enum
    vacantTeams ## for a manager who looks for a job
    representedTeams, nationalTeams, under21Teams, topEuropeanTeams, otherEuropeanTeams,
    restOfWorldTeams, nonLeagueTeams
    humanTeams ## those that people manage
  TeamLimit* = enum
    anyTeam, onlyClubs, onlyNational
  TeamRequest* = object
    ## Which teams somebody wants to choose from.
    kind*: TeamKind
    limit*: TeamLimit
    excluded*: Option[ClubId]
    newManager*: Option[int] ## the number of the player who looks for a team

const
  leastReputation = 5 ## of the other European clubs
  topReputation = 10

func isForeignClub(game: Game; id: ClubId): bool =
  ## Is it a club that plays in no league here?
  not game.isNational(id) and not game.isPlayed(id)

func isInEurope(game: Game; id: ClubId): bool = game.findContinent(id) == some(europe)

func playsHere(game: Game; id: ClubId): bool =
  ## Is its country one whose leagues are played?
  let nation = game.clubs[id].nation
  nation.isSome and game.isPlayed(nation.get)

func isOfKind(game: Game; id: ClubId; kind: TeamKind): bool =
  template club: untyped = game.clubs[id]
  case kind
  of vacantTeams: game.isPlayed(id) and not club.isReserveTeam
  of representedTeams: game.isPlayed(id)
  of nationalTeams: game.isNational(id) and not club.isUnder21
  of under21Teams: club.isUnder21
  of topEuropeanTeams:
    game.isForeignClub(id) and game.isInEurope(id) and club.reputation >= topReputation
  of otherEuropeanTeams:
    game.isForeignClub(id) and game.isInEurope(id) and not game.playsHere(id) and
      club.squadSize > 0 and club.reputation in leastReputation ..< topReputation
  of restOfWorldTeams: game.isForeignClub(id) and not game.isInEurope(id)
  of nonLeagueTeams: not game.isPlayed(id) and game.playsHere(id) and not club.isUnder21
  of humanTeams: game.findHuman(id).isSome

func fits(game: Game; id: ClubId; request: TeamRequest): bool =
  ## Does a request ask for this team?
  let isAllowed = case request.limit
    of anyTeam: true
    of onlyClubs: not game.isNational(id)
    of onlyNational: game.isNational(id)
  game.isReal(id) and game.isOfKind(id, request.kind) and isAllowed and
    (request.kind == vacantTeams or some(id) != request.excluded)

func listTeams*(game: Game; request: TeamRequest): seq[ClubId] =
  ## The teams to choose from by name, first those that people lead.
  var others: seq[ClubId]
  for id in game.clubsByName:
    if game.fits(id, request):
      if game.isLedByHuman(id): result.add id else: others.add id
  result.add others

# --- Team names ---
# Which team a name means.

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
