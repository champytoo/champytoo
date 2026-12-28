## The search for players: what to look for, and a list of who was found.

import std/[math, sequtils, strutils]
import ../sim/[amounts, games, teams]
import ../sim/teams/positions
import ../sim/transfers/search
import bars, money, names, page, rating

type
  FoundPlayer* = object
    ## A player on the page, and what others think of him.
    id*: PlayerId
    value*: float
    standing*: Standing
    isHighlyRecommended*: bool
  SearchView* = object
    team*: ClubId
    isShortlist*: bool
    isRemoving*: bool ## a click takes a player off the shortlist
    criteria*: Criteria
    words*: string ## that a name has to begin with
    funds*: float ## what the team can spend
    shown*, pageCount*: int ## pages of the list; the first is 1
    players*: seq[FoundPlayer]
  LeftButton = enum
    resetButton = "Reset", searchButton = "Search", skillsButton = "Skills", removeButton = "Remove"
  ListColumn = enum
    markColumn, nameColumn, clubColumn, placeColumn, positionColumn, valueColumn, gamesColumn,
    goalsColumn, assistsColumn, ratingColumn
  ListRow = array[ListColumn, Area]

const
  playersPerPage* = 16
  resetTarget* = ord(resetButton)
  searchTarget* = ord(searchButton)
  skillsTarget* = ord(skillsButton)
  removeTarget* = ord(removeButton)
  appointTarget* = 4
  firstPlayerTarget* = 10
  firstClubTarget* = 30
  previousTarget* = 50
  nextTarget* = 51
  firstQuestionTarget* = 70

  listArea = area(10, 124, 621, 287)
  columnWeights: array[ListColumn, int] = [3, 30, 21, 21, 12, 12, 6, 6, 6, 9]
  countHeads: array[gamesColumn .. assistsColumn, string] = ["Aps", "Gls", "Ast"]
  leftBar = area(0, 57, 1, 21) ## and as much wider as the buttons need
  leftButtonWidth = 70
  rightEdge = 639
  rightMargin = 30 ## of each text on the right
  questionBars = [area(10, 90, 621, 31), area(10, 414, 621, 31)]
  questionsPerBar = 5
  lastLeagueScout = 2

  statusTexts: array[WantedStatus, string] = [
    "Any Transfer Status", "Transfer Listed", "Listed For Loan", "Free Transfers",
    "Out Of Contract", "Contract Ends This Season"]
  positionTexts: array[WantedPosition, string] = [
    "Any Position", "Goalkeepers", "Defenders", "Midfielders", "Attackers"]
  sideTexts: array[WantedSide, string] = ["Right/Left or Centre", "Central", "Right ",
                                          "Left Sided"]
  ageTexts: array[WantedAge, string] = [
    "Any Age", "Age 15-19 yrs", "Age 15-24 yrs", "Age 20-29 yrs", "Age 25-29 yrs", "Age 30+ yrs"]
  valueTexts: array[WantedValue, string] = [
    "Any Value", "No Fee", "Value 0-25K", "Value 0-50K", "Value 0-100K", "Value 0-250K",
    "Value 0-500K", "Value 0-1M", "Value 0-2M", "Value 0-5M"]
  placeTexts: array[WantedPlace, string] = [
    "Domestic Based", "EU Nationality", "Foreign Based", "Interested Foreign Based",
    "Foreign Based Home Players", "Based Anywhere", "Nationality",
    "Recommended By League Scout 1", "Recommended By League Scout 2",
    "Recommended By League Scout 3", "Recommended By Euro Scout", "Recommended By World Scout"]
  availabilityTexts: array[bool, string] = ["Including Unavailable", "Excluding Unavailable"]
  injuryTexts: array[bool, string] = ["Including Injured", "Excluding Injured"]
  orderTexts: array[SearchOrder, string] = [
    "Sorting By Value", "Sorting By Av Rating", "Sorting By Form", "Sorting By Goals",
    "Sorting By Assists", "Sorting By Caps"]

func describeAnswer(view: SearchView; game: Game; question: Question): string =
  ## The text of the button for a question.
  template criteria: untyped = view.criteria
  case question
  of statusQuestion: statusTexts[criteria.status]
  of positionQuestion: positionTexts[criteria.position]
  of sideQuestion: sideTexts[criteria.side]
  of ageQuestion: ageTexts[criteria.age]
  of valueQuestion: valueTexts[criteria.value]
  of placeQuestion:
    let home = game.homeOf(view.team)
    placeTexts[criteria.place] &
      (if criteria.place == homePlayers: " " & game.clubs[home.get].nationality else: "")
  of availabilityQuestion: availabilityTexts[criteria.onlyAvailable]
  of injuryQuestion: injuryTexts[criteria.onlyFit]
  of orderQuestion: orderTexts[criteria.order]
  of wordsQuestion:
    if criteria.hasWords: "Searching For <" & view.words & ">" else: "Searching All Players"

func addQuestion(page: var Page; view: SearchView; game: Game; question: Question) =
  ## A button that changes what to look for. It is bright if that is not the usual.
  let isUsual = view.criteria.isUsual(question)
  let bar = questionBars[ord(question) div questionsPerBar]
  let area = bar.columns(questionsPerBar)[ord(question) mod questionsPerBar]
  let background = if isUsual: gray else: darkGray
  let rows = view.describeAnswer(game, question).splitRows
  page.addBox(area, box(background))
  if question notin {availabilityQuestion, injuryQuestion, wordsQuestion}: # these have two answers
    page.addArrows(area, background)
  page.writeCentered(area, (if rows[1] == "": rows[0 .. 0] else: rows[0 .. 1]),
                     style(tiny, if isUsual: silver else: softYellow).onBox(background))
  page.targets.add Target(number: firstQuestionTarget + ord(question), area: area,
                          box: some(box(background)))

func addLeftButton(page: var Page; view: SearchView; button: LeftButton): Target =
  ## One of the buttons at the left above the list. The one to remove players is white while it
  ## counts. Returns what can be clicked.
  let count = if view.isShortlist: 4 else: 3
  var bar = leftBar
  bar.width += count * leftButtonWidth
  let area = bar.columns(count)[ord(button)]
  let isWhite = button == removeButton and view.isRemoving
  let background = box(if isWhite: white else: gray)
  page.addButton(area, [$button], none(int), style(tiny, if isWhite: black else: white), background)
  Target(number: ord(button), area: area, box: some(background))

func addRightBar(page: var Page; view: SearchView; game: Game) =
  ## What a club can spend, and the button to replace the scout whose advice is shown.
  var buttons: seq[BarButton]
  if view.criteria.place.scout.isSome:
    buttons.add barButton(some(appointTarget), @["Re-Appoint"], tiny)
  if not game.isNational(view.team):
    let budget = "Budget : " & describePrice(roundDown(max(0, view.funds)))
    buttons.add barButton(none(int), @[budget], tiny)
  if buttons.len == 0: return
  let widths = buttons.mapIt(rightMargin + page.lettering.width(it.texts[0], tiny))
  let width = widths.sum
  page.addBar(area(rightEdge - width, leftBar.y, width + 1, leftBar.height), buttons, widths)

func listRows(): seq[ListRow] =
  ## The rows of the list, with the heads above and the foot below it.
  result = @[]
  for row in listArea.inside(2).rows(playersPerPage + 2):
    var areas: ListRow
    let columns = row.columns(columnWeights)
    for column in ListColumn: areas[column] = columns[ord(column)]
    result.add areas

func addMark(page: var Page; area: Area; scout: int) =
  ## The sign that a scout recommends a player highly.
  let isForLeague = scout <= lastLeagueScout
  let background = if isForLeague: darkestBlue
                   elif scout == europeanScout.scout.get: red
                   else: darkBlue
  page.addButton(area, ["H"], none(int), style(tiny, if isForLeague: softYellow else: silver),
                 box(background))

func describePlace(game: Game; player: Player): string =
  ## The division of a player's club if that is played, or else the country where he is.
  let club = player.club.get
  if game.isPlayed(club) and game.isReal(club):
    return game.competitions[game.clubs[club].division.get].shortName
  let base = game.baseOf(player)
  if base.isSome: game.clubs[base.get].englishShortName else: ""

func addNumbers(page: var Page; player: Player; row: ListRow) =
  ## What a player did this season.
  let season = player.clubSeason
  for (column, count) in [(gamesColumn, season.games), (goalsColumn, season.goals),
                          (assistsColumn, season.assists)]:
    page.writeLeft(row[column], " " & align($count, 2),
                   style(tiny, if count == 0: darkCyan else: cyan))
  let rating = season.averageRating
  page.addButton(row[ratingColumn], [if rating.isSome: describeRating(rating.get) else: "----"],
                 none(int), style(tiny, if rating.isSome: cyan else: black), box(darkBlue))

func addPlayer(page: var Page; view: SearchView; game: Game; found: FoundPlayer; place: int;
               row: ListRow) =
  ## One player who was found. A click on his name or his club leads to its page.
  template player: untyped = game.players[found.id]
  let nameColor = case found.standing
    of ordinary: silver
    of outOfReach: paleGray
    of hasBid: softYellow
  if found.isHighlyRecommended: page.addMark(row[markColumn], view.criteria.place.scout.get)
  page.addTarget(firstPlayerTarget + place, row[nameColumn], player = some(found.id))
  page.addTarget(firstClubTarget + place, row[clubColumn], club = player.club)
  for (column, text, style) in [
      (nameColumn, player.fullName, style(small, nameColor)),
      (clubColumn, game.clubs[player.club.get].englishShortName, style(small, lightCyan)),
      (placeColumn, game.describePlace(player), style(small, cyan)),
      (positionColumn, player.describePositions, style(tiny, gold)),
      (valueColumn, describePrice(found.value), style(tiny, orange))]:
    page.writeLeft(row[column], " " & text, style)
  page.addNumbers(player, row)

func addList(page: var Page; view: SearchView; game: Game) =
  ## Those on the page, with heads above their numbers, and what a scout's sign means below.
  page.addShade(listArea)
  let rows = listRows()
  for column in gamesColumn .. assistsColumn:
    page.addButton(rows[0][column], [countHeads[column]], none(int), style(tiny, softYellow),
                   box(gray))
  for place, found in view.players: page.addPlayer(view, game, found, place, rows[place + 1])
  let scout = view.criteria.place.scout
  if scout.isSome:
    page.addMark(rows[^1][markColumn], scout.get)
    page.writeLeft(rows[^1][nameColumn], " Highly Recommended", style(small, orange))

func searchPage*(lettering: Lettering; game: Game; view: SearchView): Page =
  ## The whole page.
  result = newPage(lettering)
  template club: untyped = game.clubs[view.team]
  result.addTitle(club.englishShortName & (if view.isShortlist: " Short List"
                                           else: " Player Search"), club.homeColors)
  result.addDate(game.weekday, game.today.get)
  if view.pageCount > 1: result.addPageCount(view.shown, view.pageCount)
  for button in resetButton .. (if view.isShortlist: removeButton else: skillsButton):
    result.targets.add result.addLeftButton(view, button)
  result.addRightBar(view, game)
  result.addList(view, game)
  result.addBottom(previousTarget, nextTarget)
  for question in Question: result.addQuestion(view, game, question)

func questionButtons*(lettering: Lettering; game: Game; view: SearchView;
                      questions: set[Question]): Page =
  ## Only the buttons for these questions, to draw them anew.
  result = newPage(lettering)
  for question in questions: result.addQuestion(view, game, question)

func removeButtonAlone*(lettering: Lettering; view: SearchView): Page =
  ## Only the button that changes what a click does. It can be clicked as before.
  result = newPage(lettering)
  discard result.addLeftButton(view, removeButton)
