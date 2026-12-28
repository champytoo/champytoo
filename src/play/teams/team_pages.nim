## What the pages of teams, players and matches share: the world, the display, the doors to other
## pages, and what is worked out for more than one of them.

import std/options
import ../../sim/bugs
import ../../sim/matches/[contests, match_ratings]
import ../../sim/teams/chosen_teams
import ../../ui/[display, round_names]
import ../../world/[guests, match_in_progress, player_facts, worlds]
import ../doors

type TeamPages* = ref object
  world*: World
  display*: Display
  doors*: Doors
  mistakes*: set[OldMistake] ## for a comparison with the original
  ignoresShirtClicks*: bool ## the same: numbers of shirts are only dragged
  kept*: set[Bug] ## the same, for what players think of their club
  hasDeadButton*: bool ## the same: nothing leads to a third page of a competition behind others

const mostWithDeadButton = 2 ## pages of competitions that can be open at the same time

func newTeamPages*(world: World; display: Display; doors: Doors): TeamPages =
  TeamPages(world: world, display: display, doors: doors)

proc readGame*(pages: TeamPages; team: ClubId): Game =
  ## The game as it is now, with the players who are made up for this team.
  result = pages.world.game
  pages.world.seatTeam(result, team)

proc readReport*(pages: TeamPages): MatchReport =
  ## The match that is played, with all that is said about it. Those who have left the game since
  ## then have no page any more.
  let (world, match) = (pages.world, pages.world.current.match)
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

proc settleChange*(pages: TeamPages; side: MatchSide): Option[Player] =
  ## Work out what a change of a team means for the match. If the captain does not play any more
  ## somebody else becomes it, and is returned.
  result = none(Player)
  pages.world.withContest(Stage(), pages.mistakes, contest):
    let captain = contest.ensureCaptain(side)
    contest.judgeChange(side)
    if captain.isSome: result = some(contest.game.players[captain.get])

proc ratePlayers*(pages: TeamPages) =
  ## Work out how good everybody in the match was so far.
  pages.world.withContest(Stage(), pages.mistakes, contest):
    contest.rateEverybody(isFinal = false)

proc canOpenCompetition*(pages: TeamPages): bool =
  ## Is there room for one more page of a competition?
  not pages.hasDeadButton or pages.doors.openCompetitions < mostWithDeadButton
