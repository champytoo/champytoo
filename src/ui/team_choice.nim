## The page where a team is chosen from a list, sorted into several kinds.

import std/[options, sequtils, strutils, unicode]
import ../sim/[games, teams]
import ../sim/teams/team_search
import languages, list_pages, names, page, page_parts

const
  rows = 15
  columns = 3
  teamsPerPage* = rows * columns
  firstKindTarget* = 80
  firstPageTarget* = 50
  listArea = area(20, 99, 601, 337)
  nameShare = 4 ## of a column, for one that the country has
  doneShare = 3 ## of the bar, for one that each page has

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
  else: game.countryCode(id)

func isOffered(kind: TeamKind; request: TeamRequest): bool =
  ## Does the button of a kind work? With a team left out, the choice is for that team.
  let isNational = kind in {nationalTeams, under21Teams}
  request.excluded.isNone or isNational != (request.limit == onlyClubs)

func target(kind: TeamKind): int = firstKindTarget + ord(kind) - ord(representedTeams)

func addKinds(page: var Page; request: TeamRequest) =
  ## The buttons for the kinds of teams.
  var buttons: seq[BarButton]
  for kind in representedTeams .. nonLeagueTeams:
    let isChosen = kind == request.kind
    let isOffered = kind.isOffered(request)
    let texts = kindButtons[kind].tr.inRows
    buttons.add barButton(if isOffered: some(kind.target) else: none(int), texts, tiny,
                          if not isOffered: lightGray elif isChosen: softYellow else: white,
                          if isChosen: darkGray else: gray)
  page.addBar(topBar, buttons)
  page.letTurnTabs(toSeq(representedTeams .. nonLeagueTeams).filterIt(it.isOffered(request))
                   .mapIt(it.target), request.kind.target)

func addParts(page: var Page; game: Game; teams: seq[ClubId]; shown, count: int; kind: TeamKind;
              leave: BarButton) =
  ## The button to leave, and one for each page of the list if there are several.
  var buttons = @[leave]
  var weights = @[doneShare]
  if count > 1:
    for number in 1 .. count:
      let isShown = number == shown
      buttons.add barButton(some(firstPageTarget + number - 1),
                            @[game.describePart(teams, number, kind)], small,
                            if isShown: softYellow else: white, if isShown: darkGray else: gray)
      weights.add 1
  page.addBar(bottomBar, buttons, weights)
  let parts = toSeq(firstPageTarget ..< firstPageTarget + count)
  let part = firstPageTarget + shown - 1
  page.letTurnTabs(parts, part)
  page.opening.columns = [parts.tabBeside(part, -1), parts.tabBeside(part, 1)]

func addList(page: var Page; game: Game; teams: seq[ClubId]; shown: int; kind: TeamKind) =
  ## The names on this page of the list, each with where the team is from.
  page.addShade(listArea)
  let lines = listArea.inside(listMargin).shiftedRows(rows)
  let first = (shown - 1) * teamsPerPage
  for i in 0 ..< min(teamsPerPage, teams.len - first):
    let id = teams[first + i]
    let cells = lines[i mod rows].columns([nameShare, 1, nameShare, 1, nameShare, 1])
    let column = 2 * (i div rows)
    page.addTarget(i, cells[column])
    page.writeLeft(cells[column], game.clubs[id].englishShortName,
                   style(large, if game.isLedByHuman(id): softYellow else: silver))
    page.writeLeft(cells[column + 1], game.describeOrigin(id, kind), style(small, orange))

func teamChoicePage*(lettering: Lettering; game: Game; request: TeamRequest; teams: seq[ClubId];
                     shown: int; canCancel = false): Page =
  ## The page of the list with the number `shown`, from 1. If the player can cancel the choice, that
  ## is in the place of `Done`.
  result = newPage(lettering)
  let count = teams.len.countPages(teamsPerPage)
  result.addTitle(if request.newManager.isNone: tr"Select Team"
                  else: tr("Player #{number} Select Team", number = request.newManager.get))
  if request.kind != vacantTeams: result.addToday(game)
  result.addPageCount(shown, count)
  if canCancel: result.back = some(escapeTarget)
  result.addParts(game, teams, shown, count, request.kind,
                  leave = if canCancel: goBackButton(escapeTarget) else: doneButton)
  if request.kind notin {vacantTeams, humanTeams} and request.limit != onlyNational:
    result.addKinds(request) # which L1 and R1 then go through instead of the parts
  result.opening.start = some(0) # in the list, as one has to be chosen
  result.addList(game, teams, shown, request.kind)
