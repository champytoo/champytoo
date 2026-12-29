## The pages about what a club or a country has done: its records, its money, its seasons in each
## competition, and the records of each season.

import std/[options, sequtils]
import ../sim/[games, named_values, teams]
import ../sim/clubs/club_history
import awards, bars, club_finances, competition_history, languages, months, names, page
import record_texts, wording
export club_history

type
  InfoTopic* = enum
    ## The pages, in the order of the buttons at the top.
    recordsAndFinances, competitionTopic, attendanceTopic, resultTopic, playerTopic, transferTopic

const
  firstChoiceTarget* = 10 ## and the others behind it
  managerTarget* = 90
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
  indent = "  "
  groundArea = area(10, 100, 621, 31)
  managerArea = area(20, 135, 601, 31)
  factArea = area(20, 170, 601, 241)
  factWeights = [3, 5, 5]
  seasonArea = area(20, 100, 601, 311)
  listMargin = 2
  seasonWeights = [1, 4, 5]

func describeGround(club: Club): string =
  if club.seats in 1 ..< club.capacity:
    tr("Stadium {ground}. Capacity {capacity} ({seats} seats).", ground = club.ground,
       capacity = club.capacity, seats = club.seats)
  else: tr("Stadium {ground}. Capacity {capacity} (all seater).", ground = club.ground,
           capacity = club.capacity)

func addGroundAndManager(page: var Page; game: Game; id: ClubId) =
  template club: untyped = game.clubs[id]
  page.addBox(groundArea, box(darkestBlue))
  page.writeCentered(groundArea, [club.describeGround], style(large, silver).onBox(darkestBlue))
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
                      record: ClubRecord) =
  ## What the record was in each season.
  page.addShade(seasonArea)
  let lines = seasonArea.inside(listMargin).rows(history.seasons.len)
  page.addSeasons(game, lines.mapIt(it.columns(seasonWeights)[0]))
  for i, book in history.seasons:
    let text = game.describeRecord(club, history, book, record, ofSeason)
    if text.isNone: continue
    let columns = lines[i].columns(seasonWeights)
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
  page.letTurn(ord(shown) - 1, ord(shown) + 1)

func chooseFirst*(game: Game; club: ClubId; history: ClubHistory; topic: InfoTopic): Option[int] =
  ## What a topic shows at first. A club that never was in a competition has nothing to show there.
  let choices = game.listChoices(club, history, topic)
  if choices.len > 0: some(choices[0].number - firstChoiceTarget) else: none(int)

func clubInfoPage*(lettering: Lettering; game: Game; id: ClubId; history: ClubHistory;
                   topic: InfoTopic; choice: Option[int]; forgetsJuly: bool): Page =
  ## A page of a club, with the pressed button of its topic. In the topic of competitions `choice`
  ## is the number of one.
  result = newPage(lettering)
  template club: untyped = game.clubs[id]
  result.addTitle(tr("{club} Info", club = club.englishLongName), club.homeColors)
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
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
      result.addCompetitionHistory(game, history, CompetitionId(choice.get), seasonArea)
    of attendanceTopic .. transferTopic:
      result.addSeasonRecords(game, id, history,
                              recordsOfTopic[topic].a.after(choice.get))
  result.addDone
  result.opening.start = some(doneTarget) # the name of the manager is no list
