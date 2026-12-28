## Let the player choose a team.

import std/options
import ../../sim/[games, named_values]
import ../../sim/teams/team_kinds
import ../../ui/[bars, display, team_choice]

type
  Chosen = object
    ## What a click on the list led to: a team, another kind of teams, or neither.
    team: Option[ClubId]
    kind: Option[TeamKind]
  TeamChoice* = object
    team*: Option[ClubId] ## none if the player left
    kind*: TeamKind ## the kind shown last

proc chooseFrom(display: Display; game: Game; request: TeamRequest; teams: seq[ClubId]): Chosen =
  ## Show the list until something else than another page of it is chosen.
  var shown = 1
  while true:
    display.show(teamChoicePage(display.lettering, game, request, teams, shown))
    let number = display.ask(ignored = some(firstPageTarget + shown - 1))
    if number == doneTarget: break
    elif number >= firstKindTarget:
      let kind = representedTeams.after(number - firstKindTarget)
      return Chosen(kind: some(kind))
    elif number >= firstPageTarget: shown = number - firstPageTarget + 1
    else: return Chosen(team: some(teams[(shown - 1) * teamsPerPage + number]))
  Chosen()

proc chooseTeam*(display: Display; game: Game; wanted: TeamRequest): TeamChoice =
  ## Let the player choose one of the teams that are wanted. If there is only one, or one that has
  ## just been offered to the player, it is taken without asking.
  var request = wanted
  if request.kind == representedTeams and request.limit == onlyNational:
    request.kind = nationalTeams
  var team = none(ClubId)
  while true:
    let teams = game.listTeams(request)
    if game.offeredClub.isSome and game.offeredClub.get in teams: team = game.offeredClub
    elif teams.len == 1: team = some(teams[0])
    if team.isSome: break
    let chosen = display.chooseFrom(game, request, teams)
    team = chosen.team
    if chosen.kind.isNone: break
    request.kind = chosen.kind.get
  TeamChoice(team: team, kind: request.kind)
