## What the pages of teams, players and matches share, and choosing a team.

import std/options
import ../../sim/[bugs, games, lists]
import ../../sim/matches/[contests, match_ratings]
import ../../sim/teams/[selection, team_search]
import ../../ui/[display, names, page_parts, team_choice]
import ../../world/[guests, match_traces, player_facts, worlds]
import ../doors

# --- Team pages ---
# The world, the display, the doors to other pages, and what is worked out for more than one page.

type TeamPages* = ref object
  world*: World
  display*: Display
  doors*: Doors
  kept*: set[Bug] ## of the original that stay
  ignoresShirtClicks*: bool ## numbers of shirts are only dragged, for tests beside the original
  offersPresets*: bool ## for tactics, which the original did not have

const
  mostWithDeadButton = 2 ## pages of competitions that can be open at the same time

func newTeamPages*(world: World; display: Display; doors: Doors; kept: set[Bug] = {}): TeamPages =
  TeamPages(world: world, display: display, doors: doors, kept: kept)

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
  pages.world.withContest(Stage(), pages.kept, contest):
    let captain = contest.ensureCaptain(side)
    contest.judgeChange(side)
    if captain.isSome: result = some(contest.game.players[captain.get])

proc ratePlayers*(pages: TeamPages) =
  ## Work out how good everybody in the match was so far.
  pages.world.withContest(Stage(), pages.kept, contest):
    contest.rateEverybody(isFinal = false)

proc canOpenCompetition*(pages: TeamPages): bool =
  ## Does a button lead to one more page of a competition? The original's was dead if two were open.
  deadCompetitionButton notin pages.kept or pages.doors.openCompetitions < mostWithDeadButton

# --- Team choice ---
# Let the player choose a team.

type
  Chosen = object
    ## What a click on the list led to: a team, another kind of teams, or neither.
    team: Option[ClubId]
    kind: Option[TeamKind]
    isGoingBack: bool
  TeamChoice = object
    team*: Option[ClubId] ## none if the player left
    kind*: TeamKind ## the kind shown last
    isGoingBack*: bool ## They have cancelled the choice, where that is not the same as `Done`.

proc chooseFrom(display: Display; game: Game; request: TeamRequest; teams: seq[ClubId];
                canCancel: bool): Chosen =
  ## Show the list until something else than another page of it is chosen.
  var shown = 1
  while true:
    display.show(teamChoicePage(display.lettering, game, request, teams, shown, canCancel))
    let number = display.ask(ignored = some(firstPageTarget + shown - 1))
    if number == doneTarget: break
    elif number == escapeTarget: return Chosen(isGoingBack: true)
    elif number >= firstKindTarget:
      let kind = representedTeams.after(number - firstKindTarget)
      return Chosen(kind: some(kind))
    elif number >= firstPageTarget: shown = number - firstPageTarget + 1
    else: return Chosen(team: some(teams[(shown - 1) * teamsPerPage + number]))
  Chosen()

proc chooseTeam*(display: Display; game: Game; wanted: TeamRequest;
                 canCancel = false): TeamChoice =
  ## Let the player choose one of the teams that are wanted. If there is only one, or one that has
  ## just been offered to the player, it is taken without asking.
  var request = wanted
  if request.kind == representedTeams and request.limit == onlyNational:
    request.kind = nationalTeams
  var team = none(ClubId)
  var isGoingBack = false
  while true:
    let teams = game.listTeams(request)
    if game.offeredClub.isSome and game.offeredClub.get in teams: team = game.offeredClub
    elif teams.len == 1: team = some(teams[0])
    if team.isSome: break
    let chosen = display.chooseFrom(game, request, teams, canCancel)
    team = chosen.team
    isGoingBack = chosen.isGoingBack
    if chosen.kind.isNone: break
    request.kind = chosen.kind.get
  TeamChoice(team: team, kind: request.kind, isGoingBack: isGoingBack)
