## The pages about what a club or a country has done: its records, its money and its competitions.

import std/[options, sequtils]
import ../sim/[games, lists, teams]
import ../sim/clubs/club_history
import awards, languages, list_pages, names, page, page_parts, records, wording

export club_history, countSeasonPages

# --- Club finances ---
# What a club has earned and spent.

type LineKind = enum
  ## The lines of the list, from the top.
  headLine, incomeLine, ticketLine, gateLine, prizeLine, saleLine, otherIncomeLine,
  expenditureLine, wageLine, bonusLine, purchaseLine, otherCostLine, profitLine, balanceLine,
  emptyLine

const
  accountWeights = [2, 1, 1, 1]
  indent = "  "
  times = [english"This Month", english"This Season", english"Last Season"]
  lineNames: array[LineKind, Text] = [
    Text"", english"Income", english"Season Ticket Sales", english"Gate Receipts",
    english"TV Revenue/Prize Money", english"Player Sales", english"Other Income",
    english"Expenditure", english"Player Wages", english"Player Bonuses",
    english"Player Purchases", english"Other Costs", english"Profit", english"Current Balance",
    Text""]

func nameColor(kind: LineKind): PaletteColor =
  case kind
  of headLine, incomeLine, expenditureLine, emptyLine: silver
  of ticketLine .. otherIncomeLine, wageLine .. otherCostLine: gold
  of profitLine, balanceLine: lightCyan

func amountFor(accounts: Accounts; kind: LineKind): float =
  ## What a line says about a time. Costs count as less than nothing.
  case kind
  of headLine, incomeLine, expenditureLine, balanceLine, emptyLine: 0
  of ticketLine: accounts[seasonTickets]
  of gateLine: accounts[gateReceipts]
  of prizeLine: accounts[prizeMoney]
  of saleLine: accounts[playerSales]
  of otherIncomeLine: accounts[otherIncome]
  of wageLine: -accounts[playerWages]
  of bonusLine: -accounts[playerBonuses]
  of purchaseLine: -accounts[playerPurchases]
  of otherCostLine: -accounts[otherCosts]
  of profitLine: accounts.profit

func addHeads(page: var Page; columns: seq[Area]) =
  page.addPanel(columns[0])
  for i, time in times:
    page.addTextBox(columns[i + 1], time.tr, style(small, lightCyan), box(darkestBlue))

func amountColor(kind: LineKind; amount: float): PaletteColor =
  ## Red is for costs and losses.
  let isRed = kind in {wageLine .. otherCostLine} or
    kind in {profitLine, balanceLine} and amount < 0
  if isRed: paleRed else: silver

func addFinances(page: var Page; club: Club; area: Area; isKnown: bool) =
  ## The accounts of this month and of two seasons. Nobody knows those of a club whose league is not
  ## played.
  let lines = area.rows(lineNames.len)
  let accounts = [club.accounts, club.thisSeason, club.lastSeason]
  for kind, name in lineNames:
    let columns = lines[ord(kind)].columns(accountWeights)
    if kind == headLine:
      page.addHeads(columns)
      continue
    page.addPanel(columns[0])
    if kind != emptyLine:
      page.writeLeft(columns[0], indent & name.tr, style(small, kind.nameColor).onShade)
    for i, account in accounts:
      let amount = if kind != balanceLine: account.amountFor(kind)
                   elif i == 0: club.balance
                   else: 0
      page.addPanel(columns[i + 1])
      if isKnown and amount != 0:
        page.writeCentered(columns[i + 1], [describeMoney(amount)],
                           style(tiny, kind.amountColor(amount)).onShade)

# --- Competition history ---
# How a club did in a competition in each season, a page for some of them.

const
  listMargin = 2
  cupWeights = [1, 9]

func buttonName(competition: Competition): seq[string] =
  ## What the button to a competition says. There is one for all leagues together.
  (if competition.kind == league: tr"League History" else: competition.name).inRows

func leagueHeads(): array[10, string] =
  ["", tr("Div", context = "the head of a column in a league table"),
   tr("Pos", context = "the head of a column in a league table"),
   tr("Pld", context = "the head of a column in a league table"),
   tr("Won", context = "the head of a column in a league table"),
   tr("Drn", context = "the head of a column in a league table"),
   tr("Lst", context = "the head of a column in a league table"),
   tr("For", context = "the head of a column in a league table"),
   tr("Agg", context = "the head of a column in a league table"),
   tr("Pts", context = "the head of a column in a league table")]

func orDash(number: int): string = (if number == 0: "-" else: $number)

func describe(game: Game; finish: LeagueFinish): seq[string] =
  ## What stands below the heads, but for the season.
  @[if int(finish.division) == 0: "-" else: game.competitions[finish.division].code,
    if finish.position == 0: "-" else: ordinal(finish.position)] &
    @[finish.played, finish.won, finish.drawn, finish.lost, finish.goalsFor, finish.goalsAgainst,
      finish.points].map(orDash)

func seasonIn(history: ClubHistory; pages: Pages; row: int): SeasonBook =
  ## What is in a row, which stays empty for seasons before the first one.
  let yearsAgo = pages.yearsAgo(row)
  if yearsAgo < history.seasons.len: history.seasons[yearsAgo] else: SeasonBook()

func addLeagueHistory(page: var Page; game: Game; history: ClubHistory; pages: Pages;
                      area: Area) =
  let heads = leagueHeads()
  let lines = area.inside(listMargin).rows(seasonsPerPage + 1)
  for i, column in lines[0].columns(heads.len):
    if i > 0:
      page.addTextBox(column, heads[i], style(small, black), box(gray))
  page.addSeasons(game, pages, lines[1 .. ^1].mapIt(it.columns(heads.len)[0]))
  for row in 0 ..< seasonsPerPage:
    let columns = lines[row + 1].columns(heads.len)
    let finish = history.seasonIn(pages, row).league
    let texts = if finish.season.isSome: game.describe(finish)
                else: newSeq[string](heads.len - 1)
    for number, text in texts:
      let column = columns[number + 1]
      if number < texts.high: page.writeCentered(column, [text], style(small, silver))
      else: page.addTextBox(column, text, style(small, silver), box(darkBlue))

func describe(finish: CupFinish): string =
  case finish.ending
  of noEnding: ""
  of winners: indent & tr"Winners"
  of runnersUp: indent & tr"Runners up"
  of lastRound: indent & finish.round.name(fullStageForm)

func addCupHistory(page: var Page; game: Game; history: ClubHistory; pages: Pages;
                   id: CompetitionId; area: Area) =
  let isTournament = game.competitions[id].kind == international
  let lines = area.inside(listMargin).rows(seasonsPerPage)
  page.addSeasons(game, pages, lines.mapIt(it.columns(cupWeights)[0]), byLastYear = isTournament)
  for row, line in lines:
    let finish = history.seasonIn(pages, row).cups[int(id)]
    if finish.season.isSome:
      page.writeLeft(line.columns(cupWeights)[1], finish.describe, style(small, silver))

func addCompetitionHistory(page: var Page; game: Game; history: ClubHistory; pages: Pages;
                           id: CompetitionId; area: Area) =
  ## A line for each season, back from this one.
  page.addShade(area)
  if game.competitions[id].kind == league: page.addLeagueHistory(game, history, pages, area)
  else: page.addCupHistory(game, history, pages, id, area)

# --- Club info ---
# The pages about what a club or a country has done: its records, its money, its seasons in each
# competition, and the records of each season.

type
  InfoTopic* = enum
    ## The pages, in the order of the buttons at the top.
    recordsAndFinances, competitionTopic, attendanceTopic, resultTopic, playerTopic, transferTopic

const
  firstChoiceTarget* = 10 ## and the others behind it
  managerTarget* = 90
  (laterSeasonsTarget*, earlierSeasonsTarget*) = (6, 7)
  topicBar = area(10, 65, 621, 31)
  choiceBar = area(10, 414, 621, 31)
  (allTimeChoice, financeChoice) = (0, 1)
  topicButtons: array[InfoTopic, Text] = [
    english("Records\n& Finances"), english"Competition History", english"Attendance Records",
    english"Record Results", english"Player Records", english"Transfer Records"]
  recordsOfTopic: array[attendanceTopic .. transferTopic, Slice[ClubRecord]] = [
    highestCrowd .. averageCrowd, highestWin .. highestDefeat, goalsInSeason .. goalsInOneMatch,
    feePaid .. feeReceived]
  recordButtons: array[ClubRecord, Text] = [
    english"Highest Attendances", english"Lowest Attendances", english"Average Attendances",
    english"Biggest Wins", english"Biggest Defeats", english"Top Goalscorers",
    english"Most Goal Assists", english"Top Average Ratings", english"Most M/O/M Awards",
    english"Most Disciplinary Points", english"Most Goals In A Match",
    english"Record Transfer Fees Paid", english"Record Transfer Fees Recouped"]
  recordNames: array[ClubRecord, Text] = [
    english"Highest Attendance", english"Lowest Attendance", english"Av Attendance",
    english"Biggest Win", english"Biggest Defeat", english"Goals In A Season",
    english"Assists In A Season", english"Average Rating", english"M/O/M Awards",
    english"Disc. Points", english"Goals In A Match", english"Transfer Fee Paid",
    english"Transfer Fee Rec"]
  groundArea = area(10, 100, 621, 31)
  managerArea = area(20, 135, 601, 31)
  factArea = area(20, 170, 601, 241)
  factWeights = [3, 5, 5]
  seasonArea = area(20, 100, 601, 311)
  seasonWeights = [1, 4, 5]

func describeGround(club: Club): string =
  if club.seats in 1 ..< club.capacity:
    tr("Stadium {ground}. Capacity {capacity} ({seats} seats).", ground = club.ground,
       capacity = club.capacity, seats = club.seats)
  else: tr("Stadium {ground}. Capacity {capacity} (all seater).", ground = club.ground,
           capacity = club.capacity)

func addGroundAndManager(page: var Page; game: Game; id: ClubId) =
  template club: untyped = game.clubs[id]
  page.addTextBox(groundArea, club.describeGround, style(large, silver), box(darkestBlue))
  page.addShade(managerArea)
  let line = managerArea.inside(listMargin)
  let manager = if club.manager.isNone: tr"Manager Unknown"
                else: tr("Manager {name}", name = game.managers[club.manager.get].fullName)
  page.writeCentered(line, [manager], style(large, lightCyan))
  if club.manager.isSome:
    page.targets.add Target(number: managerTarget, area: line, manager: club.manager)

func describeFinish(game: Game; finish: LeagueFinish): Option[RecordText] =
  if finish.season.isNone: return
  let place = tr("{place} in {division}", place = ordinal(finish.position),
                 division = game.competitions[finish.division].shortName)
  some(RecordText(what: indent & place,
                  occasion: indent & describeSeason(finish.season.get)))

func addFact(page: var Page; line: Area; name: string; fact: Option[RecordText]) =
  ## One of the records of all seasons.
  let text = fact.get(RecordText(what: indent & "-"))
  let columns = line.columns(factWeights)
  for i, words in [indent & name, text.what, text.occasion]:
    page.addPanel(columns[i])
    page.writeLeft(columns[i], words, style(small, if i == 0: gold else: silver).onShade)

func addAllTimeRecords(page: var Page; game: Game; club: ClubId; history: ClubHistory;
                       forgetsJuly: bool) =
  let lines = factArea.rows(1 + recordNames.len)
  page.addFact(lines[0], tr"League Placing", game.describeFinish(history.best.league))
  for record, name in recordNames:
    page.addFact(lines[1 + ord(record)], name.tr,
                 game.describeRecord(club, history, history.best, record, ofAllSeasons,
                                     forgetsJuly))

func addSeasonRecords(page: var Page; game: Game; club: ClubId; history: ClubHistory;
                      pages: Pages; record: ClubRecord) =
  ## What the record was in each season.
  page.addShade(seasonArea)
  let lines = seasonArea.inside(listMargin).rows(seasonsPerPage)
  page.addSeasons(game, pages, lines.mapIt(it.columns(seasonWeights)[0]))
  for row, line in lines:
    let yearsAgo = pages.yearsAgo(row)
    if yearsAgo >= history.seasons.len: break
    let text = game.describeRecord(club, history, history.seasons[yearsAgo], record, ofSeason)
    if text.isNone: continue
    let columns = line.columns(seasonWeights)
    page.writeLeft(columns[1], text.get.what, style(small, gold))
    page.writeLeft(columns[2], text.get.occasion, style(small, silver))

func listChoices(game: Game; club: ClubId; history: ClubHistory; topic: InfoTopic): seq[Tab] =
  ## The buttons of a topic.
  result = @[]
  case topic
  of recordsAndFinances:
    result.add (firstChoiceTarget + allTimeChoice, tr"All Time Records".inRows)
    if not game.isNational(club):
      result.add (firstChoiceTarget + financeChoice, tr"Financial Information".inRows)
  of competitionTopic:
    for id in game.listCompetitions(history):
      result.add (firstChoiceTarget + int(id), game.competitions[id].buttonName)
  of attendanceTopic .. transferTopic:
    for i, record in recordsOfTopic[topic].toSeq:
      result.add (firstChoiceTarget + i, recordButtons[record].tr.inRows)

func addTopics(page: var Page; shown: InfoTopic; isNational: bool) =
  var tabs: seq[Tab]
  for topic, name in topicButtons:
    let text = if topic == competitionTopic and isNational: tr"Tournament History" else: name.tr
    tabs.add (ord(topic), text.inRows)
  page.addTabs(topicBar, tabs, ord(shown))

func countPages*(game: Game; topic: InfoTopic): int =
  ## How many pages a topic has.
  if topic == recordsAndFinances: 1 else: game.countSeasonPages

func chooseFirst*(game: Game; club: ClubId; history: ClubHistory; topic: InfoTopic): Option[int] =
  ## What a topic shows at first. A club that never was in a competition has nothing to show there.
  let choices = game.listChoices(club, history, topic)
  if choices.len > 0: some(choices[0].number - firstChoiceTarget) else: none(int)

func clubInfoPage*(lettering: Lettering; game: Game; id: ClubId; history: ClubHistory;
                   pages: Pages; topic: InfoTopic; choice: Option[int]; forgetsJuly: bool): Page =
  ## A page of a club, with the pressed button of its topic. In the topic of competitions `choice`
  ## is the number of one.
  result = newPage(lettering)
  template club: untyped = game.clubs[id]
  result.addTitle(tr("{club} Info", club = club.englishLongName), club.homeColors)
  result.addToday(game)
  result.addPageCount(1 + ord(topic), topicButtons.len)
  result.addTopics(topic, game.isNational(id))
  if choice.isNone: result.addShade(area(20, 100, 601, 341))
  else:
    let choices = game.listChoices(id, history, topic)
    result.addTabs(choiceBar, choices, firstChoiceTarget + choice.get)
    case topic
    of recordsAndFinances:
      result.addGroundAndManager(game, id)
      if choice.get == allTimeChoice: result.addAllTimeRecords(game, id, history, forgetsJuly)
      else: result.addFinances(club, factArea, isKnown = game.isPlayed(id))
    of competitionTopic:
      result.addCompetitionHistory(game, history, pages, CompetitionId(choice.get), seasonArea)
    of attendanceTopic .. transferTopic:
      result.addSeasonRecords(game, id, history, pages, recordsOfTopic[topic].a.after(choice.get))
  if pages.count > 1: result.addBottom(laterSeasonsTarget, earlierSeasonsTarget)
  else: result.addDone
  result.letTurnTabs(InfoTopic.mapIt(ord(it)), ord(topic), pages, laterSeasonsTarget,
                     earlierSeasonsTarget)
