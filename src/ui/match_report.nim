## The page about a match, during it or later: how good everybody was, and the match in numbers.

import std/options
import ../sim/games
import ../sim/matches/[matches, pitch]
import ../sim/teams/lineups
import languages, match_incidents, names, page, tactics

export ReportView, isRunning, tacticsTargets

# --- Player counts ---
# The numbers about what a player did in a match, and what they mean.

type
  Count* = enum
    ## What the page of one team tells of each player. The first ones are deeds.
    passesMade, passesCompleted, passesToChance, tacklesTried, tacklesWon, tacklesAgainstChance,
    headersTried, headersWon, headersForChance, opponentsPassed, assistsGiven, shotsTried,
    shotsOnTarget, goalsScored, conditionNow, overallRating

const
  explanations: array[Count, tuple[title, text: Text]] = [
    passesMade: (english"Passes",
      english"The total number of passes made by the player during the match."),
    passesCompleted: (english"Passes Complete",
      english("The number of passes made by the player which reached the player they were " &
              "intended for.")),
    passesToChance: (english"Key Passes",
      english("The number of passes made by the player which created a goalscoring opportunity " &
              "for a team mate.")),
    tacklesTried: (english"Tackles",
      english("The total number of tackles made by the player during the match. For " &
              "goalkeepers, this is the number of interceptions.")),
    tacklesWon: (english"Tackles Won",
      english("The number of tackles made by the player which were successful. For goalkeepers, " &
              "this is the number of interceptions.")),
    tacklesAgainstChance: (english"Key Tackles",
      english("The number of tackles made by the player which prevented a goalscoring " &
              "opportunity for the opposition. For goalkeepers, this is the number of " &
              "interceptions.")),
    headersTried: (english"Headers",
      english("The total number of headers made by the player during the match. For " &
              "goalkeepers, this is his handling of high balls.")),
    headersWon: (english"Headers Won",
      english("The number of headers made by the player which were won. For goalkeepers, this " &
              "is his handling of high balls.")),
    headersForChance: (english"Key Headers",
      english("The number of key headers made by the player. These can be defensive or " &
              "attacking headers. For goalkeepers, this is his handling of high balls.")),
    opponentsPassed: (english"Runs Past Opponents",
      english"The number of times a player in possesion took on and beat an opponent."),
    assistsGiven: (english"Assists",
      english"The number goals created by the player from open play."),
    shotsTried: (english"Shots",
      english"The number of shots on goal attempted by the player."),
    shotsOnTarget: (english"Shots On Target",
      english"The number of shots attempted by the player which were on target."),
    goalsScored: (english"Goals",
      english"The number of goals scored by the player."),
    conditionNow: (english"Condition",
      english("The player's physical condition. The lower the number, the more tired/unfit the " &
              "player.")),
    overallRating: (english"Overall Rating",
      english("A rating from 1-10 indicating how well the player performed overall. The higher " &
              "the number, the better he performed."))]
  wholeCondition = 10000

func heading*(count: Count): string =
  ## What stands above the numbers.
  case count
  of passesMade: tr("Pas", context = "passes")
  of passesCompleted: tr("Cmp", context = "passes completed")
  of passesToChance: tr("Key", context = "key passes")
  of tacklesTried: tr("Tck", context = "tackles")
  of tacklesWon: tr("Won", context = "tackles won")
  of tacklesAgainstChance: tr("Key", context = "key tackles")
  of headersTried: tr("Hea", context = "headers")
  of headersWon: tr("Won", context = "headers won")
  of headersForChance: tr("Key", context = "key headers")
  of opponentsPassed: tr("Rpo", context = "runs past opponents")
  of assistsGiven: tr("Ass", context = "assists")
  of shotsTried: tr("Sh", context = "shots")
  of shotsOnTarget: tr("On", context = "shots on target")
  of goalsScored: tr("Gls", context = "goals")
  of conditionNow: tr("Con", context = "physical condition")
  of overallRating: tr("Ovr", context = "overall rating")

func explain*(count: Count): tuple[title, text: string] =
  ## What a heading stands for.
  (explanations[count].title.tr, explanations[count].text.tr)

func count*(appearance: Appearance; count: Count): int =
  ## A number about a player.
  template tallies: untyped = appearance.tallies
  func sumTried(deeds: set[Deed]): int =
    result = 0
    for deed in deeds: result += tallies[deed].tried
  func sumDone(deeds: set[Deed]): int =
    result = 0
    for deed in deeds: result += tallies[deed].done
  const headed = {headers, keyHeaders, clearances, keyClearances}
  case count
  of passesMade: {passes, keyPasses}.sumTried
  of passesCompleted: {passes, keyPasses}.sumDone
  of passesToChance: tallies[keyPasses].done
  of tacklesTried: {tackles, keyTackles}.sumTried
  of tacklesWon: tallies[tackles].done + max(0, tallies[keyTackles].done)
  of tacklesAgainstChance: max(0, tallies[keyTackles].done)
  of headersTried: headed.sumTried
  of headersWon: headed.sumDone
  of headersForChance: {keyHeaders, keyClearances}.sumDone
  of opponentsPassed: appearance.dribbles
  of assistsGiven: appearance.assists
  of shotsTried: tallies[shots].tried
  of shotsOnTarget: tallies[shots].done
  of goalsScored: appearance.goals
  of conditionNow: appearance.fitness * appearance.condition div wholeCondition
  of overallRating: appearance.rating

# --- Player numbers ---
# The players of a match in lists: how good all of them were, or in numbers what those of one team
# did.

type
  Column = enum
    ## The parts of a row about one player in the list of both teams.
    shirtColumn, cardsColumn, nameColumn, statusColumn, ratingColumn, goalsColumn
  Row = array[Column, Area]

const
  ratingsTargets: array[MatchSide, int] = [10, 30]
  countTargets* = 50 .. 65 ## the headings, which explain themselves
  ratingRows = 17 ## of the ratings half of one is free above the list, and half below
  ratingsWeights = [3, 1, 15, 4, 3, 1, 5, 3, 1, 15, 4, 3, 1]
  firstColumns: array[MatchSide, int] = [0, 7]
  countsWeights = [3, 1, 12, 4, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3]
  firstCount = 4 ## its column
  darkHeadings = {tacklesTried .. tacklesAgainstChance, opponentsPassed .. goalsScored}
  darkNumbers = {tacklesTried .. tacklesAgainstChance, opponentsPassed, assistsGiven}

func addShirt(page: var Page; number: int; area: Area) =
  page.addButton(area, [$number], none(int), style(small, cyan),
                 box(if number <= lineupSize: blue else: darkBlue))

func addName(page: var Page; report: MatchReport; side: MatchSide; number: int; name: string;
             row: Row; target: int) =
  ## A name that leads to the player, as wide as there is nothing behind it.
  template team: untyped = report.match.teams[side]
  let appearance = team.appearances[number]
  var area = row[nameColumn]
  if appearance.minuteOn == 0 and appearance.minuteOff == 0: area.width += row[statusColumn].width
  let isBest = report.match.bestTeam == team.club and report.match.bestShirt == number
  let color = if isBest: lightCyan elif appearance.rating == 0: paleGray else: silver
  let player = report.names[side][number].player
  if player.isSome: page.addTarget(target, area, player = player)
  page.writeLeft(area, " " & name & (if team.shownCaptain == number: " (c)" else: ""),
                 style(small, color))

iterator listShirts(match: Match; side: MatchSide; lastShirt: int): int =
  ## The numbers that somebody has.
  for number in 1 .. lastShirt:
    if match.teams[side].appearances[number].wearer.isSome: yield number

func rowOf(columns: openArray[Area]; down: Stretch): Row =
  result = default(Row)
  for column, area in result.mpairs:
    if ord(column) < columns.len: area = area(columns[ord(column)].across, down)

func addRatings(page: var Page; report: MatchReport; lastShirt: int) =
  ## Both teams, with how good each player was, up to the last number on a shirt.
  let columns = reportArea.inside(reportMargin).columns(ratingsWeights)
  let rows = reportArea.inside(reportMargin).down.split(ratingRows)
  for side, team in report.match.teams:
    let first = firstColumns[side]
    for number in report.match.listShirts(side, lastShirt):
      let down = Stretch(start: rows[number - 1].start + rows[0].size div 2,
                         size: rows[number - 1].size)
      let row = columns[first .. first + ord(high(Column))].rowOf(down)
      let appearance = team.appearances[number]
      page.addShirt(number, row[shirtColumn])
      page.addCards(appearance, row[cardsColumn])
      page.addName(report, side, number, report.names[side][number].fullName, row,
                   ratingsTargets[side] + number - 1)
      page.addStatus(appearance, row[statusColumn])
      if appearance.rating > 0:
        page.writeCentered(row[ratingColumn], [$appearance.rating], style(small, lightCyan))
      if appearance.goals > 0:
        page.writeCentered(row[goalsColumn], [$appearance.goals], style(tiny, softYellow))

func colorOf(count: Count; number: int): PaletteColor =
  case count
  of goalsScored: (if number == 0: darkCyan else: softYellow)
  of conditionNow: gold
  of overallRating: cyan
  else: (if count in darkNumbers: darkCyan else: cyan)

func addCounts(page: var Page; report: MatchReport; side: MatchSide; lastShirt: int) =
  ## What each player of a team did.
  let columns = reportArea.inside(reportMargin).columns(countsWeights)
  let rows = reportArea.inside(reportMargin).down.split(ratingRows)
  for count in Count:
    let area = area(columns[firstCount + ord(count)].across, rows[0])
    page.addButton(area, [count.heading], some(countTargets.a + ord(count)), style(tiny, silver),
                   box(if count in darkHeadings: darkGray else: gray))
    page.targets[^1].isHint = true
  for number in report.match.listShirts(side, lastShirt):
    let appearance = report.match.teams[side].appearances[number]
    let row = columns[0 ..< firstCount].rowOf(rows[number])
    page.addShirt(number, row[shirtColumn])
    page.addCards(appearance, row[cardsColumn])
    page.addName(report, side, number, report.nameWearer(side, number), row,
                 ratingsTargets[homeSide] + number - 1)
    page.addStatus(appearance, row[statusColumn])
    if appearance.rating == 0: continue
    for count in Count:
      let area = area(columns[firstCount + ord(count)].across, rows[number])
      let value = appearance.count(count)
      if count == overallRating: page.addBox(area, box(darkBlue))
      let style = style(small, count.colorOf(value))
      page.writeCentered(area, [$value], if count == overallRating: style.onBox(darkBlue)
                                         else: style)

# --- Match statistics ---
# A match in numbers: shots, set pieces, and who won the ball where.

const
  columnWeights = [1, 4, 1]
  sideColumns: array[MatchSide, int] = [0, 2] ## on both sides of the names
  statisticRows = 10 ## half of one is free above the numbers, and half below
  evenShare = 50 ## percent, where nobody has tried anything
  firstShare = 5 ## the first row with shares
  # The zones of each third of the pitch.
  (back, middle, front) = (1 .. 8, 9 .. 16, 17 .. 24)

func share(match: Match; zones: Slice[int]): int =
  ## How much of all that was tried in some zones the home side did, in percent. The zones
  ## count from its own goal.
  var own, all: int
  for zone in zones:
    let tried = match.teams[homeSide].zonesTried[zone]
    own += tried
    all += tried + match.teams[awaySide].zonesTried[zone.seenByOpponent]
  if all == 0: evenShare else: own * 100 div all

func listNumbers(match: Match): seq[tuple[name: string; numbers: array[MatchSide, string]]] =
  ## All rows of the page.
  template both(count: untyped): array[MatchSide, string] =
    var numbers: array[MatchSide, string]
    for side, team {.inject.} in match.teams: numbers[side] = $count
    numbers
  func shares(home, away: Slice[int]): array[MatchSide, string] =
    [$match.share(home) & "%", $(100 - match.share(away)) & "%"]
  @[(tr"Shots on goal", both(team.shotsOnTarget + team.shotsOffTarget)),
    (tr"On target", both(team.shotsOnTarget)), (tr"Off target", both(team.shotsOffTarget)),
    (tr"Corners", both(team.corners)), (tr"Free Kicks", both(team.freeKicks)),
    (tr"Defence", shares(back, front)), (tr"Midfield", shares(middle, middle)),
    (tr"Attack", shares(front, back)),
    (tr"Overall", shares(back.a .. front.b, back.a .. front.b))]

func addStatistics(page: var Page; match: Match) =
  ## Everything that the page tells.
  let columns = reportArea.inside(reportMargin).columns(columnWeights)
  let rows = reportArea.inside(reportMargin).down.split(statisticRows)
  let shift = rows[0].size div 2
  let all = match.listNumbers
  for i, (name, numbers) in all:
    let height = rows[if i < firstShare: i else: i + 1].size
    let down = Stretch(start: rows[i].start + shift, size: height)
    let color = if i in [0, all.high]: white else: lightCyan
    for side, column in sideColumns:
      let area = area(columns[column].across, down)
      page.addButton(area, [numbers[side]], none(int), style(medium, color),
                     box(darkBlue))
    page.writeCentered(area(columns[1].across, down), [name], style(large, silver))

# --- Match report ---
# The page about a match, during it or later.

func reportPage*(lettering: Lettering; game: Game; report: MatchReport; view: ReportView;
                title: string): Page =
  ## The whole page.
  let lastShirt = lineupSize + game.competitions[report.match.competition.get].substitutes
  result = reportFrame(lettering, game, report, title)
  case view
  of homePlayersView: result.addCounts(report, homeSide, lastShirt)
  of awayPlayersView: result.addCounts(report, awaySide, lastShirt)
  of incidentsView: result.addIncidents(game, report)
  of statisticsView: result.addStatistics(report.match)
  of ratingsView: result.addRatings(report, lastShirt)
  result.addButtons(game, report.match, view)
