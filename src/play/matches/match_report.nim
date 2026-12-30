## Show what is known of a match, played or going on, until the player leaves the page.

import std/options
import ../../sim/[bugs, games, teams]
import ../../sim/matches/matches
import ../../sim/teams/lineups
import ../../ui/[display, languages, match_report, names, page_parts, pictures]
import ../../world/guests
import ../teams/team_pages
import ../doors
import tactics

proc warnOfEmptyGoal*(pages: TeamPages; side: MatchSide) =
  ## Tell a person if nobody in their team is in goal. The original did not notice.
  if unnoticedEmptyGoal in pages.kept: return
  template game: untyped = pages.world.game
  let match = pages.world.current.match
  let team = match.teams[side].club.get
  let lineup = newLineup(game.clubs[team], game.competitions[match.competition.get].substitutes,
                         match.teams[side].appearances)
  if not lineup.hasSomeoneAt(goalPlace):
    pages.display.tell(Message(team: team, title: tr"Empty Goal", text: tr(
      "Nobody in your team is in goal, so every shot on target will go in.")))

proc changeTeam*(pages: TeamPages; side: MatchSide) =
  ## Let a person change their team during a match. It cannot go on without a captain.
  let team = pages.world.current.match.teams[side].club.get
  pages.showTactics(TacticsRequest(team: team, side: side))
  pages.warnOfEmptyGoal(side)
  let captain = pages.settleChange(side)
  if captain.isSome:
    let text = tr("You have not selected a team captain, so {player} has been set as captain.",
                  player = captain.get.fullName)
    pages.display.tell(Message(team: team, title: tr"Captain", text: text))

proc waitForChoice(display: Display; view: ReportView): int =
  ## Explain the headings that the pointer is on, until something else is clicked.
  while display.look.isSome: discard # what is still held from the page before
  var explained = none(int)
  var chosen = none(int)
  while chosen.isNone:
    let target = display.look
    if target != explained:
      if target.isSome and target.get in countTargets:
        let (title, text) = Count.clicked(target.get, countTargets.a).explain
        display.change(hintPage(display.lettering, title, text, isFirst = explained.isNone))
      elif explained.isSome: display.change(endOfHint(display.lettering))
    explained = if target.isSome and target.get in countTargets: target else: none(int)
    if target.isSome and target.get notin countTargets and target.get != ord(view):
      chosen = target
  chosen.get

proc openTactics(pages: TeamPages; match: Match; side: MatchSide) =
  ## Show the tactics of a team during the match. Only a person may change them.
  let team = match.teams[side].club.get
  if pages.world.game.isLedByHuman(team):
    pages.changeTeam(side)
    pages.ratePlayers
  else: pages.showTactics(TacticsRequest(team: team, side: side))

proc showReport(pages: TeamPages; title: string) =
  ## Show the match that is remembered now. The title says which part of it is over.
  let (world, display) = (pages.world, pages.display)
  var view = ratingsView
  while true:
    let report = pages.readReport
    display.show(world.withTeam(report.match.teams[homeSide].club.get,
                                reportPage(display.lettering, world.game, report, view, title)))
    if world.game.isRunning(report.match): display.waitForRelease
    let choice = display.waitForChoice(view)
    if choice == doneTarget: return
    elif choice in 0 .. ord(high(ReportView)): view = ReportView.clicked(choice)
    else:
      for side, target in tacticsTargets:
        if choice == target:
          display.visit: pages.openTactics(report.match, side)

proc showMatch*(pages: TeamPages; title: string) =
  ## The same with the ground behind it.
  let world = pages.world
  let ground = world.game.clubs[world.current.match.venue]
  pages.doors.showOnPhoto(@(ground.groundPhotos), proc () = pages.showReport(title))
