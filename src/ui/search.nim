## The search for players: what to look for, how much of each skill, and who was found.

import std/[math, options, sequtils, strutils]
import ../sim/[games, teams]
import ../sim/clubs/finances
import ../sim/transfers/search
import languages, menus, names, page, page_parts, wording

# --- Search ---
# The page with what to look for, and a list of who was found.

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
    offersPresets*: bool ## which the original did not have
    preset*: string ## the name of the one that was used last, or ""
    criteria*: Criteria
    words*: string ## that a name has to begin with
    funds*: float ## what the team can spend
    shown*, pageCount*: int ## pages of the list; the first is 1
    players*: seq[FoundPlayer]
  LeftButton = enum
    resetButton, searchButton, skillsButton, removeButton, presetsButton
  ListColumn = enum
    markColumn, nameColumn, clubColumn, placeColumn, positionColumn, valueColumn, gamesColumn,
    goalsColumn, assistsColumn, ratingColumn
  ListRow = array[ListColumn, Area]

const
  playersPerPage* = 16
  (resetTarget*, searchTarget*, skillsTarget*, removeTarget*) = (0, 1, 2, 3)
  appointTarget* = 4
  presetsTarget* = 5
  firstPlayerTarget* = 10
  firstClubTarget* = 30
  previousTarget* = 50
  nextTarget* = 51
  firstQuestionTarget* = 70

  leftTargets: array[LeftButton, int] = [
    resetTarget, searchTarget, skillsTarget, removeTarget, presetsTarget]
  listArea = area(10, 124, 621, 287)
  columnWeights: array[ListColumn, int] = [3, 30, 21, 21, 12, 12, 6, 6, 6, 9]
  countHeads: array[gamesColumn .. assistsColumn, Text] = [
    english"Aps", english"Gls", english"Ast"]
  leftButtonWidth = 70
  rightMargin = 30 ## of each text on the right
  presetMargin = 8 ## on both sides of the name of a preset
  questionBars = [area(10, 90, 621, 31), lowerBar]
  questionsPerBar = 5
  lastLeagueScout = 2 ## counted from 0; behind them are those for Europe and the world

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
  of presetsButton: tr"Presets"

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
    tr("Nationality {nationality}", nationality = game.clubs[game.countryOf(team).get].nationality)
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
  page.targets.add Target(number: firstQuestionTarget + ord(question), area: area,
                          box: some(box(background)))
  if question notin {availabilityQuestion, injuryQuestion, wordsQuestion}: # these have two answers
    page.addArrows(area, background)
  page.writeCentered(area, rows, style(tiny, if isUsual: silver else: softYellow).onBox(background))

func leftButtons(view: SearchView): seq[LeftButton] =
  ## Those above the list. The one to remove players is only there for the shortlist.
  result = @[resetButton, searchButton, skillsButton]
  if view.isShortlist: result.add removeButton
  elif view.offersPresets: result.add presetsButton

func leftArea(view: SearchView): Area = cornerArea(view.leftButtons.len * leftButtonWidth + 1)

func addLeftButton(page: var Page; view: SearchView; button: LeftButton): Target =
  ## One of the buttons at the left above the list. The one to remove players is white while it
  ## counts. Returns what can be clicked.
  let buttons = view.leftButtons
  let area = view.leftArea.columns(buttons.len)[buttons.find(button)]
  let isWhite = button == removeButton and view.isRemoving
  let background = box(if isWhite: white else: gray)
  page.addTextBox(area, button.name, style(tiny, if isWhite: black else: white), background)
  Target(number: leftTargets[button], area: area, box: some(background))

func addRightBar(page: var Page; view: SearchView; game: Game): int =
  ## What a club can spend, and the button to replace the scout whose advice is shown. Returns how
  ## wide that is.
  result = 0
  var buttons: seq[BarButton]
  if view.criteria.place.scout.isSome:
    buttons.add barButton(some(appointTarget), @[tr"Re-Appoint"], tiny)
  if not game.isNational(view.team):
    let budget = tr("Budget : {money}",
                    money = describePrice(roundDown(max(0, view.funds))))
    buttons.add barButton(none(int), @[budget], tiny)
  if buttons.len == 0: return
  let widths = buttons.mapIt(rightMargin + page.lettering.width(it.texts[0], tiny))
  result = widths.sum + 1
  page.addBar(cornerArea(result, isOnRight = true), buttons, widths)

func addPresetName(page: var Page; view: SearchView; rightWidth: int) =
  ## Which preset was used last, between the buttons on the left and what is on the right.
  let left = view.leftArea
  let x = left.x + left.width + presetMargin
  let room = cornerArea(rightWidth, isOnRight = true).x - presetMargin - x
  page.writeLeft(area(x, left.y, room, left.height), view.preset, style(tiny, softYellow))

func listRows(): seq[ListRow] =
  ## The rows of the list, with the heads above and the foot below it.
  result = @[]
  for row in listArea.inside(listMargin).rows(playersPerPage + 2):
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
  page.addTextBox(area, "H", style(tiny, if isForLeague: softYellow else: silver), box(background))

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
  page.addTextBox(row[ratingColumn], if rating.isSome: describeRating(rating.get) else: "----",
                  style(tiny, if rating.isSome: cyan else: black), box(darkBlue))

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
    page.addTextBox(rows[0][column], countHeads[column].tr, style(tiny, softYellow), box(gray))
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
  result.addToday(game)
  result.addPageCount(view.shown, view.pageCount)
  for button in view.leftButtons:
    result.targets.add result.addLeftButton(view, button)
  let rightWidth = result.addRightBar(view, game)
  if view.preset != "": result.addPresetName(view, rightWidth)
  result.addList(view, game)
  result.addBottom(previousTarget, nextTarget)
  if view.players.len > 0: result.opening.start = some(firstPlayerTarget)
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

# --- Presets ---
# The page with the searches that the player has kept.

func presetsTitle*(): string = tr"Search Presets"

func describeCount*(players: int; affordable: Option[int]): string =
  ## How many a preset finds, and how many of them are not worth more than the team can spend.
  result = trCount(players, "1 player", "{count} players")
  if affordable.isSome and players > 0:
    result = tr("{players}, {number} within budget", players = result, number = affordable.get)

func presetsView*(presets: seq[SearchPreset]; last: string): PickView =
  ## The button beside a preset deletes it, and the one above them keeps another. The `last` one
  ## that was used is marked.
  PickView(title: presetsTitle(), action: tr"Save Preset", canAct: true, rowButton: tr"Delete",
           rows: presets.mapIt(PickRow(name: it.name, isMarked: it.name == last)))

# --- Skill limits ---
# The page for how much of each skill a search is for.

type
  LimitChange = object
    ## What a button does to the limits.
    skill*: Attribute
    limit*: Limit
    step*: int

const
  resetLimitsTarget* = 0
  firstLimitTarget = 1 ## of four in each row: less and more for the least, and for the most
  buttonsPerRow = 4
  limitsArea = area(10, 90, 621, 351)
  headWeights = [8, 6, 6]
  rowWeights = [8, 1, 4, 1, 1, 4, 1]
  buttonColumns = [1, 3, 4, 6]
  buttonSigns = ["-", "+", "-", "+"]
  numberColumns: array[Limit, int] = [2, 5]

func title(skill: Attribute): string =
  case skill
  of adaptability: tr"Adaptability"
  of aggression: tr"Aggression"
  of bigOccasion: tr"Big Occasion"
  of character: tr"Character"
  of consistency: tr"Consistency"
  of creativity: tr"Creativity"
  of determination: tr"Determination"
  of dirtiness: tr"Dirtiness"
  of dribbling: tr"Dribbling"
  of flair: tr"Flair"
  of heading: tr"Heading/Aerial Ability"
  of influence: tr"Influence"
  of injuryProneness: tr"Injury Proneness"
  of offTheBall: tr"Off The Ball"
  of pace: tr"Pace/Rushing Out"
  of passing: tr"Passing"
  of positioning: tr"Positioning"
  of setPieces: tr"Set Pieces"
  of shooting: tr"Shooting"
  of stamina: tr"Stamina"
  of strength: tr"Strength"
  of tackling: tr"Tackling/Shot Stopping"
  of technique: tr"Technique"

func rowAreas(row: int; weights: openArray[int]): seq[Area] =
  ## The areas in a row of the list; the one with the number 0 has the heads.
  limitsArea.rows(searchedSkills.len + 1)[row].columns(weights)

func addNumber(page: var Page; place: int; limit: Limit; limits: SkillLimits; isNew: bool) =
  ## One limit of the skill at a place of the list. It is `isNew` on a page that is there already.
  let area = rowAreas(place + 1, rowWeights)[numberColumns[limit]]
  let kept = 2 * place + ord(limit)
  let plain = style(small, silver)
  if isNew: page.putBack(area, kept)
  else:
    page.addPanel(area)
    page.keep(area, kept)
  page.writeCentered(area, [$limits[searchedSkills[place]][limit]],
                     if isNew: plain else: plain.onShade)

func addSkill(page: var Page; place: int; limits: SkillLimits) =
  ## The row of a skill, with the buttons to change its limits.
  let areas = rowAreas(place + 1, rowWeights)
  page.addPanel(areas[0])
  page.writeLeft(areas[0], "  " & searchedSkills[place].title, style(small, gold).onShade)
  let first = firstLimitTarget + buttonsPerRow * place
  for i, column in buttonColumns:
    page.addButton(areas[column], [buttonSigns[i]], some(first + i), style(small, cyan),
                   box(darkBlue), repeats = true)
  for limit in Limit: page.letStep(first + 2 * ord(limit), first + 2 * ord(limit) + 1)
  for limit in Limit: page.addNumber(place, limit, limits, isNew = false)

func skillLimitsPage*(lettering: Lettering; game: Game; team: ClubId; limits: SkillLimits): Page =
  ## The whole page, for the search of a team.
  result = newPage(lettering)
  template club: untyped = game.clubs[team]
  result.addTitle(tr("{club} Search Attributes", club = club.englishShortName), club.homeColors)
  result.addToday(game)
  let reset = tr("Reset", context = "what a search is for")
  result.addBar(cornerButtonArea, [barButton(some(resetLimitsTarget), @[reset], tiny)])
  let heads = rowAreas(0, headWeights)
  result.addPanel(heads[0])
  for i, text in [tr"Minimum Value", tr"Maximum Value"]:
    result.addTextBox(heads[i + 1], text, style(tiny, silver), box(gray))
  for place in 0 .. searchedSkills.high: result.addSkill(place, limits)
  result.addDone
  result.opening.start = some(firstLimitTarget)

func findChange*(number: int): LimitChange =
  ## What the button with this number changes.
  let button = (number - firstLimitTarget) mod buttonsPerRow
  LimitChange(skill: searchedSkills[(number - firstLimitTarget) div buttonsPerRow],
              limit: if button < 2: least else: most, step: if button mod 2 == 0: -1 else: 1)

func changedLimit*(lettering: Lettering; change: LimitChange; limits: SkillLimits): Page =
  ## Only the number that was changed.
  result = newPage(lettering)
  result.addNumber(searchedSkills.find(change.skill), change.limit, limits, isNew = true)
