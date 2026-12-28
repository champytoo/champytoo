## Show what is known of a match, played or going on, until the player leaves the page.

import std/options
import ../sim/[games, matches, teams]
import ../ui/[bars, display, ground_photos, hints, match_report, names, player_counts]
import doors, own_backstage, tactics

const noCaptainTitle = "Captain"

proc changeTeam*(backstage: OwnBackstage; side: MatchSide) =
  ## Let a person change their team during a match. It cannot go on without a captain.
  let team = backstage.world.current.match.teams[side].club.get
  backstage.showTactics(TacticsRequest(team: team, side: side))
  let captain = backstage.settleChange(side)
  if captain.isSome:
    let text = "You have not selected a team captain, so " & captain.get.fullName &
      " has been set as captain."
    backstage.display.tell(Message(team: team, title: noCaptainTitle, text: text))

proc waitForChoice(display: Display; view: ReportView): int =
  ## Explain the headings that the pointer is on, until something else is clicked.
  while display.look.isSome: discard # what is still held from the page before
  var explained = none(int)
  var chosen = none(int)
  while chosen.isNone:
    let target = display.look
    if target != explained:
      if target.isSome and target.get in countTargets:
        let (title, text) = explanations[Count.clicked(target.get, countTargets.a)]
        display.change(hintPage(display.lettering, title, text, isFirst = explained.isNone))
      elif explained.isSome: display.change(endOfHint(display.lettering))
    explained = if target.isSome and target.get in countTargets: target else: none(int)
    if target.isSome and target.get notin countTargets and target.get != ord(view):
      chosen = target
  chosen.get

proc openTactics(backstage: OwnBackstage; game: Game; match: Match; side: MatchSide) =
  ## Show the tactics of a team during the match. Only a person may change them.
  let team = match.teams[side].club.get
  if game.isLedByHuman(team):
    backstage.changeTeam(side)
    backstage.ratePlayers
  else: backstage.showTactics(TacticsRequest(team: team, side: side))

proc showReport(backstage: OwnBackstage; title: string) =
  ## Show the match that is remembered now. The title says which part of it is over.
  let display = backstage.display
  var view = ratingsView
  while true:
    let report = backstage.readReport
    let game = backstage.readGame(report.match.teams[homeSide].club.get)
    display.show(reportPage(display.lettering, game, report, view, title))
    if game.isRunning(report.match): display.waitForRelease
    let choice = display.waitForChoice(view)
    if choice == doneTarget: return
    elif choice in 0 .. ord(high(ReportView)): view = ReportView.clicked(choice)
    else:
      for side, target in tacticsTargets:
        if choice == target:
          display.visit: backstage.openTactics(game, report.match, side)

proc showMatch*(backstage: OwnBackstage; title: string) =
  ## The same with the ground behind it.
  let world = backstage.world
  let ground = world.game.clubs[world.current.match.venue]
  backstage.doors.showOnPhoto(@(ground.groundPhotos), proc () = backstage.showReport(title))
