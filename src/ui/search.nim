## The search for players: what to look for, and a list of who was found.

import std/[math, sequtils, strutils]
import ../sim/[amounts, games, teams]
import ../sim/transfers/search
import bars, languages, money, names, page, position_names, rating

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
    resetButton, searchButton, skillsButton, removeButton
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
  countHeads: array[gamesColumn .. assistsColumn, Text] = [
    english"Aps", english"Gls", english"Ast"]
  leftBar = area(0, 57, 1, 21) ## and as much wider as the buttons need
  leftButtonWidth = 70
  rightEdge = 639
  rightMargin = 30 ## of each text on the right
  questionBars = [area(10, 90, 621, 31), area(10, 414, 621, 31)]
  questionsPerBar = 5
  lastLeagueScout = 2

  statusTexts: array[WantedStatus, Text] = [
    english"Any Transfer Status", english"Transfer Listed", english"Listed For Loan",
    english"Free Transfers", english"Out Of Contract", english"Contract Ends This Season"]
  positionTexts: array[WantedPosition, Text] = [
    english"Any Position", english"Goalkeepers", english"Defenders", english"Midfielders",
    english"Attackers"]
  ageTexts: array[WantedAge, Text] = [
    english"Any Age", english"Age 15-19 yrs", english"Age 15-24 yrs", english"Age 20-29 yrs",
    english"Age 25-29 yrs", english"Age 30+ yrs"]
  valueTexts: array[WantedValue, Text] = [
    english"Any Value", english"No Fee", english"Value 0-25K", english"Value 0-50K",
    english"Value 0-100K", english"Value 0-250K", english"Value 0-500K", english"Value 0-1M",
    english"Value 0-2M", english"Value 0-5M"]
  orderTexts: array[SearchOrder, Text] = [
    english"Sorting By Value", english"Sorting By Av Rating", english"Sorting By Form",
    english"Sorting By Goals", english"Sorting By Assists", english"Sorting By Caps"]

func name(button: LeftButton): string =
  case button
  of resetButton: tr("Reset", context = "what a search is for")
  of searchButton: tr("Search", context = "a button")
  of skillsButton: tr"Skills"
  of removeButton: tr("Remove", context = "players from the shortlist")

func describe(side: WantedSide): string =
  case side
  of anySide: tr"Right/Left or Centre"
  of centralSide: tr("Central", context = "players for a side of the pitch")
  of rightSided: tr("Right", context = "players for a side of the pitch")
  of leftSided: tr("Left Sided", context = "players for a side of the pitch")

func describePlace(game: Game; team: ClubId; place: WantedPlace): string =
  ## Where players are from, or who recommends them.
  case place
  of basedAtHome: tr"Domestic Based"
  of fromEuropeanUnion: tr"EU Nationality"
  of basedAbroad: tr"Foreign Based"
  of interestedAbroad: tr"Interested Foreign Based"
  of homePlayersAbroad: tr"Foreign Based Home Players"
  of anywhere: tr"Based Anywhere"
  of homePlayers:
    tr("Nationality {nationality}", nationality = game.clubs[game.homeOf(team).get].nationality)
  of firstLeagueScout: tr"Recommended By League Scout 1"
  of secondLeagueScout: tr"Recommended By League Scout 2"
  of thirdLeagueScout: tr"Recommended By League Scout 3"
  of europeanScout: tr"Recommended By Euro Scout"
  of worldScout: tr"Recommended By World Scout"

func describeAnswer(view: SearchView; game: Game; question: Question): string =
  ## The text of the button for a question.
  template criteria: untyped = view.criteria
  case question
  of statusQuestion: statusTexts[criteria.status].tr
  of positionQuestion: positionTexts[criteria.position].tr
  of sideQuestion: criteria.side.describe
  of ageQuestion: ageTexts[criteria.age].tr
  of valueQuestion: valueTexts[criteria.value].tr
  of placeQuestion: game.describePlace(view.team, criteria.place)
  of availabilityQuestion:
    if criteria.onlyAvailable: tr"Excluding Unavailable" else: tr"Including Unavailable"
  of injuryQuestion:
    if criteria.onlyFit: tr"Excluding Injured" else: tr"Including Injured"
  of orderQuestion: orderTexts[criteria.order].tr
  of wordsQuestion:
    if criteria.hasWords: tr("Searching For <{words}>", words = view.words)
    else: tr"Searching All Players"

func addQuestion(page: var Page; view: SearchView; game: Game; question: Question) =
  ## A button that changes what to look for. It is bright if that is not the usual.
  let isUsual = view.criteria.isUsual(question)
  let bar = questionBars[ord(question) div questionsPerBar]
  let area = bar.columns(questionsPerBar)[ord(question) mod questionsPerBar]
  let background = if isUsual: gray else: darkGray
  let rows = view.describeAnswer(game, question).inRows
  page.addBox(area, box(background))
  if question notin {availabilityQuestion, injuryQuestion, wordsQuestion}: # these have two answers
    page.addArrows(area, background)
  page.writeCentered(area, rows, style(tiny, if isUsual: silver else: softYellow).onBox(background))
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
  page.addButton(area, [button.name], none(int), style(tiny, if isWhite: black else: white),
                 background)
  Target(number: ord(button), area: area, box: some(background))

func addRightBar(page: var Page; view: SearchView; game: Game) =
  ## What a club can spend, and the button to replace the scout whose advice is shown.
  var buttons: seq[BarButton]
  if view.criteria.place.scout.isSome:
    buttons.add barButton(some(appointTarget), @[tr"Re-Appoint"], tiny)
  if not game.isNational(view.team):
    let budget = tr("Budget : {money}",
                    money = describePrice(roundDown(max(0, view.funds))))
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
    page.addButton(rows[0][column], [countHeads[column].tr], none(int), style(tiny, softYellow),
                   box(gray))
  for place, found in view.players: page.addPlayer(view, game, found, place, rows[place + 1])
  let scout = view.criteria.place.scout
  if scout.isSome:
    page.addMark(rows[^1][markColumn], scout.get)
    page.writeLeft(rows[^1][nameColumn], " " & tr"Highly Recommended", style(small, orange))

func searchPage*(lettering: Lettering; game: Game; view: SearchView): Page =
  ## The whole page.
  result = newPage(lettering)
  template club: untyped = game.clubs[view.team]
  let name = club.englishShortName
  result.addTitle(if view.isShortlist: tr("{club} Short List", club = name)
                  else: tr("{club} Player Search", club = name), club.homeColors)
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
