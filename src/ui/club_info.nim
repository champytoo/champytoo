## The pages about what a club or a country has done: its records, its money, its seasons in each
## competition, and the records of each season.

import std/[options, sequtils]
import ../sim/[games, named_values, teams]
import ../sim/clubs/club_history
import awards, bars, club_finances, competition_history, months, names, page, record_texts, wording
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
  topicButtons: array[InfoTopic, array[2, string]] = [
    ["Records", "& Finances"], ["Competition", "History"], ["Attendance", "Records"],
    ["Record", "Results"], ["Player", "Records"], ["Transfer", "Records"]]
  nationalCompetitions = "Tournament"
  recordsOfTopic: array[attendanceTopic .. transferTopic, Slice[ClubRecord]] = [
    highestCrowd .. averageCrowd, highestWin .. highestDefeat, goalsInSeason .. goalsInOneMatch,
    feePaid .. feeReceived]
  recordButtons: array[ClubRecord, array[2, string]] = [
    ["Highest", "Attendances"], ["Lowest", "Attendances"], ["Average", "Attendances"],
    ["Biggest", "Wins"], ["Biggest", "Defeats"], ["Top", "Goalscorers"], ["Most Goal", "Assists"],
    ["Top Average", "Ratings"], ["Most M/O/M", "Awards"], ["Most Disciplinary", "Points"],
    ["Most Goals", "In A Match"], ["Record Transfer", "Fees Paid"],
    ["Record Transfer", "Fees Recouped"]]
  recordNames: array[ClubRecord, string] = [
    "Highest Attendance", "Lowest Attendance", "Av Attendance", "Biggest Win", "Biggest Defeat",
    "Goals In A Season", "Assists In A Season", "Average Rating", "M/O/M Awards", "Disc. Points",
    "Goals In A Match", "Transfer Fee Paid", "Transfer Fee Rec"]
  indent = "  "
  groundArea = area(10, 100, 621, 31)
  managerArea = area(20, 135, 601, 31)
  factArea = area(20, 170, 601, 241)
  factWeights = [3, 5, 5]
  seasonArea = area(20, 100, 601, 311)
  listMargin = 2
  seasonWeights = [1, 4, 5]

func describeGround(club: Club): string =
  result = "Stadium " & club.ground & ". Capacity " & $club.capacity
  result.add (if club.seats in 1 ..< club.capacity: " (" & $club.seats & " seats)."
              else: " (all seater).")

func addGroundAndManager(page: var Page; game: Game; id: ClubId) =
  template club: untyped = game.clubs[id]
  page.addBox(groundArea, box(darkestBlue))
  page.writeCentered(groundArea, [club.describeGround], style(large, silver).onBox(darkestBlue))
  page.addShade(managerArea)
  let line = managerArea.inside(listMargin)
  let name = if club.manager.isSome: game.managers[club.manager.get].fullName else: "Unknown"
  page.writeCentered(line, ["Manager " & name], style(large, lightCyan))
  if club.manager.isSome:
    page.targets.add Target(number: managerTarget, area: line, manager: club.manager)

func describeFinish(game: Game; finish: LeagueFinish): Option[RecordText] =
  if finish.season.isNone: return
  some(RecordText(what: indent & ordinal(finish.position) & " in " &
                        game.competitions[finish.division].shortName,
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
  page.addFact(lines[0], "League Placing", game.describeFinish(history.best.league))
  for record, name in recordNames:
    page.addFact(lines[1 + ord(record)], name,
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
    result.add (firstChoiceTarget + allTimeChoice, @["All Time", "Records"])
    if not game.isNational(club):
      result.add (firstChoiceTarget + financeChoice, @["Financial", "Information"])
  of competitionTopic:
    for id in game.listCompetitions(history):
      result.add (firstChoiceTarget + int(id), game.competitions[id].buttonName)
  of attendanceTopic .. transferTopic:
    for i, record in recordsOfTopic[topic].toSeq:
      result.add (firstChoiceTarget + i, @(recordButtons[record]))

func addTopics(page: var Page; shown: InfoTopic; isNational: bool) =
  var tabs: seq[Tab]
  for topic, texts in topicButtons:
    tabs.add (ord(topic), @texts)
    if topic == competitionTopic and isNational: tabs[^1].texts[0] = nationalCompetitions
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
  result.addTitle(club.englishLongName & " Info", club.homeColors)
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
