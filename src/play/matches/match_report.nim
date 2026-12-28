## Show what is known of a match, played or going on, until the player leaves the page.

import std/options
import ../../sim/[games, teams]
import ../../sim/matches/matches
import ../../ui/[bars, display, ground_photos, hints, match_report, names, player_counts]
import ../teams/team_pages
import ../doors
import tactics

const noCaptainTitle = "Captain"

proc changeTeam*(pages: TeamPages; side: MatchSide) =
  ## Let a person change their team during a match. It cannot go on without a captain.
  let team = pages.world.current.match.teams[side].club.get
  pages.showTactics(TacticsRequest(team: team, side: side))
  let captain = pages.settleChange(side)
  if captain.isSome:
    let text = "You have not selected a team captain, so " & captain.get.fullName &
      " has been set as captain."
    pages.display.tell(Message(team: team, title: noCaptainTitle, text: text))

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

proc openTactics(pages: TeamPages; game: Game; match: Match; side: MatchSide) =
  ## Show the tactics of a team during the match. Only a person may change them.
  let team = match.teams[side].club.get
  if game.isLedByHuman(team):
    pages.changeTeam(side)
    pages.ratePlayers
  else: pages.showTactics(TacticsRequest(team: team, side: side))

proc showReport(pages: TeamPages; title: string) =
  ## Show the match that is remembered now. The title says which part of it is over.
  let display = pages.display
  var view = ratingsView
  while true:
    let report = pages.readReport
    let game = pages.readGame(report.match.teams[homeSide].club.get)
    display.show(reportPage(display.lettering, game, report, view, title))
    if game.isRunning(report.match): display.waitForRelease
    let choice = display.waitForChoice(view)
    if choice == doneTarget: return
    elif choice in 0 .. ord(high(ReportView)): view = ReportView.clicked(choice)
    else:
      for side, target in tacticsTargets:
        if choice == target:
          display.visit: pages.openTactics(game, report.match, side)

proc showMatch*(pages: TeamPages; title: string) =
  ## The same with the ground behind it.
  let world = pages.world
  let ground = world.game.clubs[world.current.match.venue]
  pages.doors.showOnPhoto(@(ground.groundPhotos), proc () = pages.showReport(title))
