## What goes on behind the pages of a match, of tactics, of teams and of players.

import std/options
import ../sim/[chosen_teams, contests, match_ratings]
import ../ui/[display, round_names]
import ../world/[guests, match_in_progress, player_facts]
import ../world/worlds except Desk
import doors

type OwnBackstage* = ref object
  world*: World
  display*: Display
  doors*: Doors
  mistakes*: set[OldMistake] ## for a comparison with the original
  ignoresShirtClicks*: bool ## the same: numbers of shirts are only dragged
  overflowsDemands*: bool ## the same: a few players ask for too much
  hasDeadButton*: bool ## the same: nothing leads to a third page of a competition behind others

const mostWithDeadButton = 2 ## pages of competitions that can be open at the same time

func newBackstage*(world: World; display: Display; doors: Doors): OwnBackstage =
  OwnBackstage(world: world, display: display, doors: doors)

proc readGame*(backstage: OwnBackstage; team: ClubId): Game =
  ## The game as it is now, with the players who are made up for this team.
  result = backstage.world.game
  backstage.world.seatTeam(result, team)

proc readReport*(backstage: OwnBackstage): MatchReport =
  ## The match that is played, with all that is said about it. Those who have left the game since
  ## then have no page any more.
  let (world, match) = (backstage.world, backstage.world.current.match)
  result = MatchReport(match: match, names: world.current.names)
  result.occasion = world.game.nameRound(match.competition.get, match.round, shortForm)
  for side, team in match.teams:
    for shirt, appearance in team.appearances:
      result.names[side][shirt].player = none(PlayerId)
      if appearance.wearer.isNone or world.isForgotten(appearance.wearer.get): continue
      let player = world.readPlayer(appearance.wearer.get)
      if (player.firstName, player.secondName) == (result.names[side][shirt].firstName,
                                                   result.names[side][shirt].secondName):
        result.names[side][shirt].player = appearance.wearer

proc settleChange*(backstage: OwnBackstage; side: MatchSide): Option[Player] =
  ## Work out what a change of a team means for the match. If the captain does not play any more
  ## somebody else becomes it, and is returned.
  result = none(Player)
  backstage.world.withContest(Stage(), backstage.mistakes, contest):
    let captain = contest.ensureCaptain(side)
    contest.judgeChange(side)
    if captain.isSome: result = some(contest.game.players[captain.get])

proc ratePlayers*(backstage: OwnBackstage) =
  ## Work out how good everybody in the match was so far.
  backstage.world.withContest(Stage(), backstage.mistakes, contest):
    contest.rateEverybody(isFinal = false)

proc canOpenCompetition*(backstage: OwnBackstage): bool =
  ## Is there room for one more page of a competition?
  not backstage.hasDeadButton or backstage.doors.openCompetitions < mostWithDeadButton
