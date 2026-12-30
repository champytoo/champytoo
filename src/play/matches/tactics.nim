## Show the page of a team's tactics until the player leaves it.

import std/[math, options, sequtils]
import ../../sim/[games, teams]
import ../../sim/matches/[match_plans, matches]
import ../../sim/teams/lineups
import ../../ui/[display, languages, names, page_parts, tactics, wording]
import ../../world/[guests, player_facts, worlds]
import ../teams/team_pages

type
  TacticsRequest* = object
    team*: ClubId
    side*: MatchSide ## that the team is, if there is a match
    isShootout*: bool ## five players have to be named for it
  Session = object
    ## What has happened since the page was opened.
    request: TacticsRequest
    clubBefore: Club
    matchBefore: Match
    comingOn, goingOff: seq[string] ## the players that were exchanged
    formation: Option[int]
      ## The one that was found or chosen. It stays until somebody is moved, though another one may
      ## have the same places.

func shirtRange(first: int): Slice[int] = first .. first + shirtCount - 1
  ## The targets of all shirts, from the first one on.

func placeRange(): Slice[int] = placeTarget .. placeTarget + lastPlace

proc prepare(pages: TeamPages; session: Session): Tactics =
  ## All that the page shows.
  template game: untyped = pages.world.game
  let (request, match) = (session.request, pages.world.current.match)
  let substitutes =
    if match.competition.isSome: game.competitions[match.competition.get].substitutes else: 0
  result = Tactics(team: request.team, side: request.side, isShootout: request.isShootout,
                   isOurs: game.isLedByHuman(request.team), match: match,
                   lineup: newLineup(game.clubs[request.team], substitutes,
                                     match.teams[request.side].appearances),
                   nextMatch: pages.world.findNextMatch(request.team, game.today.get))
  result.formation = session.formation
  if result.formation.isNone: result.formation = result.lineup.findFormation

proc moveDuty(display: Display; tactics: var Tactics; duty: Duty; picked: int) =
  ## Let another player do what the mark that is dragged stands for.
  let marks = shirtRange(dutyTargets[duty])
  let goals = marks.toSeq.filterIt(tactics.lineup.plays(it - marks.a + 1))
  let target = display.askWhereDropped(DragRanges(woken: marks, goals: goals))
  if target.isNone: return
  let number = picked - marks.a + 1
  let other = if target.get in marks: target.get - marks.a + 1
              elif target.get in shirtRange(nameTarget): target.get - nameTarget + 1
              else: return
  if other == number or not tactics.lineup.plays(other): return
  template club: untyped = tactics.lineup.club
  case duty
  of captaincy:
    club.captain = other
    club.isCaptainChosen = true
  of penalties: club.changePenaltyTaker(number, other, tactics.isShootout)
  of corners: club.corners = other
  of freeKicks: club.freeKicks = other

proc movePlayer(display: Display; tactics: var Tactics; session: var Session; picked: int) =
  ## Put a player at another place, or with the right button tell him where to run.
  let number = picked - playerTarget + 1
  let isRun = display.wasRightButton
  let goals = placeRange().toSeq.filterIt(not isRun or it != placeTarget + goalPlace)
  let target = display.askWhereDropped(DragRanges(stopped: shirtRange(playerTarget),
                                                  woken: placeRange(), goals: goals))
  if target.isNone or target.get notin placeRange(): return
  let place = target.get - placeTarget
  if isRun:
    if place != goalPlace: tactics.lineup.club.shirts[number].run = place
  elif place != tactics.lineup.club.shirts[number].place:
    tactics.lineup.movePlayer(number, place)
    session.formation = none(int)

func describePlayer(world: World; tactics: Tactics; number: int): string =
  ## The number and name of a player, as a message names him.
  let lineup = tactics.lineup
  world.withTeam(tactics.team):
    $number & " " & describeWearer(lineup.club, world.game.players, number, lineup.shirtsInUse)

proc bringOn(display: Display; world: World; tactics: var Tactics; session: var Session;
             picked: int): bool =
  ## Bring on the player whose shirt is dragged onto that of another, or the other way round. True
  ## if the page has to be shown again.
  let shirts = shirtRange(shirtTarget)
  let team = tactics.match.teams[tactics.side]
  func sortOut(target: int): Option[tuple[coming, leaving: int]] =
    team.sortOut(picked - shirts.a + 1, target - shirts.a + 1)
  let goals = shirts.toSeq.filterIt(it == picked or it.sortOut.isSome)
  let target = display.askWhereDropped(DragRanges(goals: goals))
  if target.isNone or target.get notin shirts: return false
  let players = target.get.sortOut
  if players.isNone: return false
  let (coming, leaving) = players.get
  template competition: untyped = world.game.competitions[tactics.match.competition.get]
  if tactics.match.teams[tactics.side].canSubstitute(competition):
    tactics.match.substitute(tactics.side, tactics.lineup.club, coming, leaving)
    session.comingOn.add world.describePlayer(tactics, coming)
    session.goingOff.add world.describePlayer(tactics, leaving)
  else:
    display.tell(Message(team: tactics.team, title: tr"Maximum Subs",
      text: trCount(competition.mostSubstitutions,
        "A maximum of {number} substitutions may be made in {competition} matches.",
        "A maximum of {number} substitutions may be made in {competition} matches.",
        number = numberWord(competition.mostSubstitutions), competition = competition.name)))
  true

proc drag(display: Display; world: World; tactics: var Tactics; session: var Session;
          picked: int): bool =
  ## Do what dragging this target means. True if the page has to be shown again.
  for duty, first in dutyTargets:
    if picked in shirtRange(first):
      display.moveDuty(tactics, duty, picked)
      return true
  if picked in shirtRange(playerTarget):
    display.movePlayer(tactics, session, picked)
    true
  else: display.bringOn(world, tactics, session, picked)

proc undo(pages: TeamPages; session: var Session) =
  ## Bring back what the page began with.
  let team = session.request.team
  pages.world.game.clubs[team].takeLineup(session.clubBefore)
  pages.world.current.match = session.matchBefore
  session = Session(request: session.request, clubBefore: session.clubBefore,
                    matchBefore: session.matchBefore)

proc turn(display: Display; choice, count: int): int =
  ## The next of so many choices, or the one before it if the left half was clicked.
  floorMod(choice + (if display.wasLeftHalf: -1 else: 1), count)

proc showRules(pages: TeamPages; fixture: Fixture) =
  ## Show how a match is decided.
  let rules = pages.world.game.describeRules(fixture.competition, fixture.round)
  pages.display.tell(Message(competition: some(fixture.competition), title: tr"Match Rules",
                             text: rules))

proc useButton(pages: TeamPages; tactics: var Tactics; session: var Session; number: int): bool =
  ## Do what a click on one of the buttons means. True if that changes something to store.
  template club: untyped = tactics.lineup.club
  case number
  of formationTarget:
    let formation = pages.display.turn(tactics.formation.get(-1), allFormations.len)
    pages.world.withTeam(tactics.team):
      tactics.lineup.useFormation(formation, pages.world.game.players)
    session.formation = some(formation)
    return true
  of styleTarget:
    club.currentStyle =
      passingStyle + pages.display.turn(club.currentStyle - passingStyle, styles.len)
    return true
  of undoTarget: pages.undo(session)
  of rulesTarget: pages.showRules(tactics.nextMatch.get)
  else: discard # the button to leave, or a name, whose page has been shown already
  false

proc waitForChange(pages: TeamPages; tactics: var Tactics; session: var Session): int =
  ## Wait until something was clicked or dragged so that the page has to be shown again. Returns the
  ## number of the target.
  let display = pages.display
  while true:
    result = display.ask
    let isDragged = display.isDraggable(result)
    let hasChanged = if isDragged: display.drag(pages.world, tactics, session, result)
                     else: pages.useButton(tactics, session, result)
    if hasChanged:
      pages.world.game.clubs[tactics.team] = tactics.lineup.club
      if tactics.lineup.appearances.isSome: pages.world.current.match = tactics.match
    if hasChanged or not isDragged: return

proc confirmSubstitutions(pages: TeamPages; session: var Session) =
  ## Ask whether the players shall really be exchanged, and if not bring everything back.
  if session.comingOn.len == 0: return
  let choice = tr("You have chosen to bring on {players} to replace {others}.",
                  players = session.comingOn.joinNames, others = session.goingOff.joinNames)
  let message = Message(team: session.request.team, title: tr"Confirm Substitution",
                        text: choice & " " & tr"Complete the substitution ?")
  if not pages.display.confirm(message): pages.undo(session)

proc showTactics*(pages: TeamPages; request: TacticsRequest) =
  ## Show the page of a team's tactics.
  let (world, display, team) = (pages.world, pages.display, request.team)
  var session = Session(request: request, clubBefore: world.game.clubs[team],
                        matchBefore: world.current.match)
  if world.game.isLedByHuman(team): world.game.clubs[team].nameTakers(request.isShootout)
  var number = -1
  while number != doneTarget:
    var tactics = pages.prepare(session)
    session.formation = tactics.formation
    display.show(world.withTeam(team, tacticsPage(display.lettering, world.game, tactics)))
    number = pages.waitForChange(tactics, session)
  pages.confirmSubstitutions(session)
