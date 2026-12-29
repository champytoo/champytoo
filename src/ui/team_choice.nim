## The page where a team is chosen from a list, sorted into several kinds.

import std/[options, strutils, unicode]
import ../sim/[games, teams]
import ../sim/teams/team_kinds
import languages, page, page_parts

const
  rows = 15
  columns = 3
  teamsPerPage* = rows * columns
  firstKindTarget* = 80
  firstPageTarget* = 50
  listArea = area(20, 99, 601, 337)
  listMargin = 2
  nameShare = 4 ## of a column, for one that the country has
  kindsBar = area(10, 65, 621, 31)
  doneShare = 3 ## of the bar, for one that each page has
  countrySize = 3 ## letters

  # The kinds that have a button, and what it says.
  kindButtons: array[representedTeams .. nonLeagueTeams, Text] = [
    english"Represented Teams", english"International Teams", english"Under 21 Teams",
    english"Top European Teams", english"Other European Teams", english"Rest Of The World",
    english"Non League Teams"]

func name(game: Game; teams: seq[ClubId]; place: int): string =
  ## What the list calls the team at a place, or nothing if there is none.
  if place in 0 ..< teams.len: game.clubs[teams[place]].englishShortName else: ""

func shorten(name, other: string): string =
  ## As many letters of a name as tell it from another.
  let (letters, others) = (name.toRunes, other.toRunes)
  var count = 1
  while count < letters.len and count <= others.len and letters[count - 1] == others[count - 1]:
    inc count
  $letters[0 ..< min(count, letters.len)]

func describePart(game: Game; teams: seq[ClubId]; number: int; kind: TeamKind): string =
  ## Which names are on a page of the list, such as `A - Lin`.
  let next = number * teamsPerPage
  let start = next - teamsPerPage
  var first = start
  if number == 1 and kind in {vacantTeams, representedTeams, nationalTeams}:
    while first < teams.len and game.isLedByHuman(teams[first]): inc first # not in their place
  let last = min(next, teams.len) - 1
  result = shorten(game.name(teams, first), game.name(teams, start - 1)) & " - " &
    shorten(game.name(teams, last), game.name(teams, next))
  let under21 = result.find("U21")
  if under21 >= 0: result.setLen(under21)

func describeOrigin(game: Game; id: ClubId; kind: TeamKind): string =
  ## Where a team is from, for behind its name.
  template club: untyped = game.clubs[id]
  if club.isNational: tr("(Int)", context = "the team of a country")
  elif kind == vacantTeams: "(" & game.competitions[club.division.get].code & ")"
  elif club.nation.isNone: "()"
  else: "(" & game.clubs[club.nation.get].englishShortName.runeSubStr(0, countrySize) & ")"

func isOffered(kind: TeamKind; request: TeamRequest): bool =
  ## Does the button of a kind work? With a team left out, the choice is for that team.
  let isNational = kind in {nationalTeams, under21Teams}
  request.excluded.isNone or isNational != (request.limit == onlyClubs)

func addKinds(page: var Page; request: TeamRequest) =
  ## The buttons for the kinds of teams.
  var buttons: seq[BarButton]
  for kind in representedTeams .. nonLeagueTeams:
    let isChosen = kind == request.kind
    let isOffered = kind.isOffered(request)
    let number = firstKindTarget + ord(kind) - ord(representedTeams)
    let texts = kindButtons[kind].tr.inRows
    buttons.add barButton(if isOffered: some(number) else: none(int), texts, tiny,
                          if not isOffered: lightGray elif isChosen: softYellow else: white,
                          if isChosen: darkGray else: gray)
  page.addBar(kindsBar, buttons)

func addParts(page: var Page; game: Game; teams: seq[ClubId]; shown, count: int; kind: TeamKind) =
  ## The button to leave, and one for each page of the list if there are several.
  var buttons = @[doneButton]
  var weights = @[doneShare]
  if count > 1:
    for number in 1 .. count:
      let isShown = number == shown
      buttons.add barButton(some(firstPageTarget + number - 1),
                            @[game.describePart(teams, number, kind)], small,
                            if isShown: softYellow else: white, if isShown: darkGray else: gray)
      weights.add 1
  page.addBar(bottomBar, buttons, weights)
  let shownTarget = firstPageTarget + shown - 1
  page.letTurn(shownTarget - 1, shownTarget + 1)

func addList(page: var Page; game: Game; teams: seq[ClubId]; shown: int; kind: TeamKind) =
  ## The names on this page of the list, each with where the team is from.
  page.addShade(listArea)
  let inner = listArea.inside(listMargin)
  let across = inner.across.split([nameShare, 1, nameShare, 1, nameShare, 1])
  let down = inner.down.split(rows + 1)
  let first = (shown - 1) * teamsPerPage
  for i in 0 ..< min(teamsPerPage, teams.len - first):
    let id = teams[first + i]
    let line = down[i mod rows]
    let row = Stretch(start: line.start + down[0].size div 2, size: line.size)
    let column = 2 * (i div rows)
    let nameArea = area(across[column], row)
    page.addTarget(i, nameArea)
    page.writeLeft(nameArea, game.clubs[id].englishShortName,
                   style(large, if game.isLedByHuman(id): softYellow else: silver))
    page.writeLeft(area(across[column + 1], row), game.describeOrigin(id, kind),
                   style(small, orange))

func teamChoicePage*(lettering: Lettering; game: Game; request: TeamRequest; teams: seq[ClubId];
                     shown: int): Page =
  ## The page of the list with the number `shown`, from 1.
  result = newPage(lettering)
  let count = (teams.len + teamsPerPage - 1) div teamsPerPage
  result.addTitle(if request.newManager.isNone: tr"Select Team"
                  else: tr("Player #{number} Select Team", number = request.newManager.get))
  if request.kind != vacantTeams and game.today.isSome:
    result.addDate(game.weekday, game.today.get)
  if count > 1: result.addPageCount(shown, count)
  if request.kind notin {vacantTeams, humanTeams} and request.limit != onlyNational:
    result.addKinds(request)
  result.addParts(game, teams, shown, count, request.kind)
  result.addList(game, teams, shown, request.kind)
