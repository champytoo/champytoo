## People who begin to play: which teams they can lead, and what kind of manager they are at first.

import std/options
import ../[games, teams]
import ../teams/team_kinds

const
  mostHumans* = 16 ## people who play the same game, in the original
  startReputation = 85

func requestVacantTeam*(game: Game; number: int; mostHumans = int.high): TeamRequest =
  ## The teams for the person with this number. In the original one too many could look for a team,
  ## but got none.
  result.kind = vacantTeams
  if game.humans.len < mostHumans: result.newManager = some(number)

func mayLead*(game: Game; team: ClubId; firstName, secondName: string): bool =
  ## Can somebody with this name begin at a team? At a national team only its own manager can.
  if not game.isNational(team): return true
  let manager = game.clubs[team].manager
  manager.isSome and game.managers[manager.get].firstName == firstName and
    game.managers[manager.get].secondName == secondName

func newManager*(game: Game; team: ClubId; firstName, secondName: string): Manager =
  ## The next person to play, from the country of the team. They are not at the team yet.
  Manager(firstName: firstName, secondName: secondName,
          nation: if game.isNational(team): some(team) else: game.clubs[team].nation,
          human: some(HumanId(game.humans.len)), reputation: startReputation)
