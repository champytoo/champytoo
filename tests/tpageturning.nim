## Which buttons lead to the page before and after, for the shoulder buttons of a controller.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils]
import app/[clickables, controller, exchange, player_input]
import sim/[games, random]
import sim/competitions/[standings, tables]
import sim/teams/team_kinds
import ui/[club_info, competition_tables, controls, credits, lettering, letters, menus, page,
           page_parts, squad, team_choice]
import invented_files, own_games, own_leaders, suites
from folders import newFolder

type Way = tuple[back, on: Option[int]] ## the numbers of the buttons, if there are any

const
  (first, second) = (CompetitionId(0), CompetitionId(1))
  linesOfDivision = 20
  linesOfGroup = 4
  creation = [startTargets[newGameItem], 0, doneTarget, 1, 1, yesTarget, doneTarget]
  toClubInfo = [ord(squadsItem), 0, ord(generalButton)]

func findWay(page: Page): Way =
  func find(turning: Turning): Option[int] =
    let targets = page.targets.filterIt(it.turning == some(turning))
    if targets.len == 0: none(int) else: some(targets[0].number)
  (find(toPreviousPage), find(toNextPage))

func way(back, on: int): Way = (some(back), some(on))

proc turnThroughClubInfo(): seq[int] =
  ## What somebody clicks who turns the pages about a club until there are no more.
  let folder = newFolder()
  let turned = new seq[int]
  var hasBegun = false
  proc prepare(clicker: Clicker; world: World) =
    (clicker.numbers, clicker.words) = (creation.toDeque, ["", "Ada", "Lovelace"].toDeque)
    clicker.skipsNews = true
    clicker.decide = proc (clicker: Clicker) =
      let next = clicker.exchange.readControls.filterIt(it.turning == some(toNextPage))
      if not hasBegun and not clicker.isAtMenu: clicker.click(doneTarget)
      elif not hasBegun:
        hasBegun = true
        clicker.numbers = toClubInfo[1 .. ^1].toDeque
        clicker.click(toClubInfo[0])
      elif next.len == 0: clicker.leave
      else:
        turned[].add next[0].number
        clicker.click(next[0].number)
  discard folder.playWith(newAutosave(folder / "autosave"), Random(state: 1997), prepare,
                          gameFolder = inventedFolder)
  turned[]

suite "the way through the pages of a screen":
  let lettering = readGameFonts().measure

  test "goes from the top of a table to its bottom, and then to the next table":
    var game = Game()
    for name in ["One", "Two"]: game.competitions.add Competition(name: name)
    game.clubs.add Club(longName: "Town")
    func list(count: int): seq[TablePart] =
      result = @[TablePart(competition: first, count: min(count, mostLines),
                           isWhole: count <= mostLines)]
      if count > mostLines:
        result.add TablePart(competition: first, first: count - mostLines, count: mostLines)
      result.add TablePart(competition: second, count: linesOfGroup, isWhole: true)
    proc ways(count: int): seq[Way] =
      result = @[]
      let parts = list(count)
      let table = LeagueTable(lines: newSeq[Standing](count))
      for shown in 0 .. parts.high:
        result.add tablePage(lettering, game, parts, shown, table, overall).findWay
    check ways(linesOfDivision) == [way(previousTableTarget, otherPartTarget),
                                    way(otherPartTarget, nextTableTarget),
                                    way(previousTableTarget, nextTableTarget)]
    check ways(linesOfGroup)[0] == way(previousTableTarget, nextTableTarget)

  test "goes through the list of teams, which has a button for each page":
    var game = Game()
    for number in 1 .. 2 * teamsPerPage + 1:
      game.clubs.add Club(englishShortName: "Town " & $number)
    let teams = toSeq(game.clubs.ids)
    proc way(shown: int): Way =
      teamChoicePage(lettering, game, TeamRequest(kind: humanTeams), teams, shown).findWay
    check way(1) == (none(int), some(firstPageTarget + 1))
    check way(2) == (some(firstPageTarget), some(firstPageTarget + 2))
    check way(3) == (some(firstPageTarget + 1), none(int))

  test "leaves the same team of the list selected, or the last one of a shorter page":
    const (teamsOnLast, chosen) = (18, teamsPerPage - 5) # in the third column, and the last has two
    var game = Game()
    for number in 1 .. teamsPerPage + teamsOnLast:
      game.clubs.add Club(englishShortName: "Town " & $number)
    let teams = toSeq(game.clubs.ids)
    var (controller, screen) = (Controller(), Screen())
    proc show(shown: int): int =
      ## The number of what is selected.
      let page = teamChoicePage(lettering, game, TeamRequest(kind: humanTeams), teams, shown)
      var clickables = Clickables()
      for target in page.targets: clickables.add target
      screen.page = ShownPage(number: screen.page.number + 1, opening: page.findOpening,
                              controls: clickables.listControls(OpenPages.default))
      for event in controller.rest(screen): screen.mouse = event.mouse
      controller.findSelected(screen).get.number
    check show(1) == 0
    let row = screen.page.controls.filterIt(it.number == chosen)[0].middle
    (screen.mouse.x, screen.mouse.y) = (row.x, row.y)
    for (command, shown, selected) in [(nextPageCommand, 2, teamsOnLast - 1),
                                       (previousPageCommand, 1, chosen)]:
      for event in controller.press(screen, command): screen.mouse = event.mouse
      check show(shown) == selected

  test "goes through the credits":
    check creditsPage(lettering, Game(), "", 1).findWay == (none(int), some(nextTarget))
    check creditsPage(lettering, Game(), "", 2).findWay == way(backTarget, nextTarget)

  test "goes through what there is to know about a club, in a game that is played":
    check turnThroughClubInfo() == toSeq(1 .. ord(high(InfoTopic)))
