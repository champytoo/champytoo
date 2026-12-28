## Show what is known of a match, played or going on, until the player leaves the page.

import std/options
import ../sim/[games, matches, teams]
import ../ui/[bars, display, hints, match_report, names, player_counts]
import backstage, tactics

const noCaptainTitle = "Captain"

proc changeTeam*(display: Display; backstage: Backstage; side: MatchSide) =
  ## Let a person change their team during a match. It cannot go on without a captain.
  let team = backstage.readMatch.teams[side].club.get
  display.showTactics(backstage, TacticsRequest(team: team, side: side))
  let captain = backstage.settleChange(side)
  if captain.isSome:
    display.tell(Message(team: team, title: noCaptainTitle,
      text: "You have not selected a team captain, so " & captain.get.fullName &
        " has been set as captain."))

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

proc openTactics(display: Display; backstage: Backstage; game: Game; match: Match;
                 side: MatchSide) =
  ## Show the tactics of a team during the match. Only a person may change them.
  let team = match.teams[side].club.get
  if game.isLedByHuman(team):
    display.changeTeam(backstage, side)
    backstage.ratePlayers
  else: display.showTactics(backstage, TacticsRequest(team: team, side: side))

proc showReport*(display: Display; backstage: Backstage; title: string) =
  ## Show the match that is remembered now. The title says which part of it is over.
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
          display.visit: display.openTactics(backstage, game, report.match, side)
