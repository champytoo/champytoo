## Show the page of a team's tactics until the player leaves it.

import std/[math, options]
import ../sim/[games, lineups, matches, substitutions, teams]
import ../ui/[bars, display, names, tactics]
import backstage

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
    chosenFormation: Option[int] ## with the button; another one may have the same places

const numberWords = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine",
                     "ten", "eleven", "twelve"]

func shirtRange(first: int): Slice[int] = first .. first + shirtCount - 1
  ## The targets of all shirts, from the first one on.

func placeRange(): Slice[int] = placeTarget .. placeTarget + lastPlace

proc prepare(backstage: Backstage; game: Game; session: Session): Tactics =
  ## All that the page shows.
  let (request, match) = (session.request, backstage.readMatch)
  let substitutes =
    if match.competition.isSome: game.competitions[match.competition.get].substitutes else: 0
  result = Tactics(team: request.team, side: request.side, isShootout: request.isShootout,
                   isOurs: game.isLedByHuman(request.team), match: match,
                   lineup: newLineup(game.clubs[request.team], substitutes,
                                     match.teams[request.side].appearances),
                   nextMatch: backstage.findNextMatch(request.team, game.today.get))
  result.formation = if session.chosenFormation.isSome: session.chosenFormation
                     else: result.lineup.findFormation

proc moveDuty(display: Display; tactics: var Tactics; duty: Duty; picked: int) =
  ## Let another player do what the mark that is dragged stands for.
  let marks = shirtRange(dutyTargets[duty])
  let target = display.askWhereDropped(DragRanges(woken: marks))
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
  let target = display.askWhereDropped(DragRanges(stopped: shirtRange(playerTarget),
                                                  woken: placeRange()))
  if target.isNone or target.get notin placeRange(): return
  let place = target.get - placeTarget
  if isRun:
    if place != goalPlace: tactics.lineup.club.shirts[number].run = place
  elif place != tactics.lineup.club.shirts[number].place:
    tactics.lineup.movePlayer(number, place)
    session.chosenFormation = none(int)

func describePlayer(game: Game; lineup: Lineup; number: int): string =
  ## The number and name of a player, as a message names him.
  $number & " " & describeWearer(lineup.club, game.players, number, lineup.shirtsInUse)

proc bringOn(display: Display; game: Game; tactics: var Tactics; session: var Session;
             picked: int): bool =
  ## Bring on the player whose shirt is dragged onto that of another, or the other way round. True
  ## if the page has to be shown again.
  let target = display.askWhereDropped(DragRanges())
  if target.isNone or target.get notin shirtRange(shirtTarget): return false
  let players = tactics.match.teams[tactics.side].sortOut(picked - shirtTarget + 1,
                                                          target.get - shirtTarget + 1)
  if players.isNone: return false
  let (coming, leaving) = players.get
  template competition: untyped = game.competitions[tactics.match.competition.get]
  if tactics.match.teams[tactics.side].canSubstitute(competition):
    tactics.match.substitute(tactics.side, tactics.lineup.club, coming, leaving)
    session.comingOn.add game.describePlayer(tactics.lineup, coming)
    session.goingOff.add game.describePlayer(tactics.lineup, leaving)
  else:
    display.tell(Message(team: tactics.team, title: "Maximum Subs",
      text: "A maximum of " & numberWords[competition.mostSubstitutions] &
        " substitutions may be made in " & competition.name & " matches."))
  true

proc drag(display: Display; game: Game; tactics: var Tactics; session: var Session;
          picked: int): bool =
  ## Do what dragging this target means. True if the page has to be shown again.
  for duty, first in dutyTargets:
    if picked in shirtRange(first):
      display.moveDuty(tactics, duty, picked)
      return true
  if picked in shirtRange(playerTarget):
    display.movePlayer(tactics, session, picked)
    true
  else: display.bringOn(game, tactics, session, picked)

proc undo(backstage: Backstage; session: var Session) =
  ## Bring back what the page began with.
  let team = session.request.team
  var club = backstage.readGame(team).clubs[team]
  club.takeLineup(session.clubBefore)
  backstage.storeClub(team, club)
  backstage.storeMatch(session.matchBefore)
  session = Session(request: session.request, clubBefore: session.clubBefore,
                    matchBefore: session.matchBefore)

proc turn(display: Display; choice, count: int): int =
  ## The next of so many choices, or the one before it if the left half was clicked.
  floorMod(choice + (if display.wasLeftHalf: -1 else: 1), count)

proc useButton(display: Display; backstage: Backstage; game: Game; tactics: var Tactics;
               session: var Session; number: int): bool =
  ## Do what a click on one of the buttons means. True if that changes something to store.
  template club: untyped = tactics.lineup.club
  case number
  of formationTarget:
    let formation = display.turn(tactics.formation.get(-1), allFormations.len)
    tactics.lineup.useFormation(formation, game.players)
    session.chosenFormation = some(formation)
    return true
  of styleTarget:
    club.currentStyle = 1 + display.turn(club.currentStyle - 1, styles.len)
    return true
  of undoTarget: backstage.undo(session)
  of rulesTarget: backstage.openRules(tactics.nextMatch.get)
  else: discard # the button to leave, or a name, whose page has been shown already

proc waitForChange(display: Display; backstage: Backstage; game: Game; tactics: var Tactics;
                   session: var Session): int =
  ## Wait until something was clicked or dragged so that the page has to be shown again. Returns the
  ## number of the target.
  while true:
    result = display.ask
    let isDragged = display.isDraggable(result)
    let hasChanged = if isDragged: display.drag(game, tactics, session, result)
                     else: display.useButton(backstage, game, tactics, session, result)
    if hasChanged:
      backstage.storeClub(tactics.team, tactics.lineup.club)
      if tactics.lineup.appearances.isSome: backstage.storeMatch(tactics.match)
    if hasChanged or not isDragged: return

proc confirmSubstitutions(display: Display; backstage: Backstage; session: var Session) =
  ## Ask whether the players shall really be exchanged, and if not bring everything back.
  if session.comingOn.len == 0: return
  let question = "You have chosen to bring on " & session.comingOn.joinNames & " to replace " &
    session.goingOff.joinNames & ". Complete the substitution ?"
  if not display.confirm(Message(team: session.request.team, title: "Confirm Substitution",
                                 text: question)):
    backstage.undo(session)

proc showTactics*(display: Display; backstage: Backstage; request: TacticsRequest) =
  ## Show the page of a team's tactics.
  let team = request.team
  var game = backstage.readGame(team)
  var session = Session(request: request, clubBefore: game.clubs[team],
                        matchBefore: backstage.readMatch)
  if game.isLedByHuman(team):
    game.clubs[team].nameTakers(request.isShootout)
    backstage.storeClub(team, game.clubs[team])
  var number = -1
  while number != doneTarget:
    let now = backstage.readGame(team)
    var tactics = backstage.prepare(now, session)
    display.show(tacticsPage(display.lettering, now, tactics))
    number = display.waitForChange(backstage, now, tactics, session)
  display.confirmSubstitutions(backstage, session)
