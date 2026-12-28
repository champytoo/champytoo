## The page about what a manager has done.

import std/[options, strutils]
import ../sim/games
import ../sim/managers/career_notes
import ../sim/players/careers
import ../sim/transfers/transfers
import bars, main_menu, money, months, names, page, round_names, wording

type CareerPage* = object
  ## What the page shows.
  manager*: ManagerId
  topic*: CareerTopic
  notes*: seq[CareerNote] ## all about this topic, the latest first
  shown*: int ## the number of the page, from 1
  writesWrongPlaces*: bool ## `111st` and the like, as the original does

const
  topicTexts: array[CareerTopic, seq[string]] = [
    @["Entire", "Career"], @["Job", "Changes"], @["Competition", "Progress"],
    @["Competitions", "Won"], @["Final League", "Positions"], @["Promotions &", "Relegations"],
    @["Players", "Sold"], @["Players", "Signed"], @["Manager", "Awards"],
    @["Performance", "Points"]]
  topBar = area(10, 65, 621, 31)
  lowerBar = area(10, 414, 621, 31)
  topicsPerBar = 5
  (previousTarget*, nextTarget*) = (20, 21)

  notesPerPage = 15
  listArea = area(10, 99, 621, 312)
  listMargin = 2
  listWeights = [2, 8, 4]
  spaceBetweenSeasons = 2

func pageCount*(career: CareerPage): int =
  max(1, (career.notes.len + notesPerPage - 1) div notesPerPage)

func describeFee(arrival: Arrival): string =
  ## What a player cost.
  describePrice(arrival.fee) & (if arrival.isByTribunal: "T" else: "") &
    (if arrival.hasExchange: "p/x" else: "")

func describeSale(game: Game; deal: Deal): string =
  case deal.arrival.kind
  of onLoan: "Loaned out $1 to $2" % [deal.fullName, game.clubs[deal.club].englishShortName]
  of withoutFee: "Released $1 on a free transfer" % deal.fullName
  of unlisted, listed, onRequest, contractEnding, asPlayerManager:
    "Sold $1 to $2 for $3" % [deal.fullName, game.clubs[deal.club].englishShortName,
                              deal.arrival.describeFee]

func describeSigning(game: Game; deal: Deal): string =
  case deal.arrival.kind
  of onLoan: "Loaned in $1 from $2" % [deal.fullName, game.clubs[deal.club].englishShortName]
  of withoutFee: "Signed $1 on a free transfer" % deal.fullName
  of unlisted, listed, onRequest, contractEnding, asPlayerManager:
    "Signed $1 from $2 for $3" % [deal.fullName, game.clubs[deal.club].englishShortName,
                                  deal.arrival.describeFee]

func describeRound(game: Game; note: CareerNote): string =
  ## How far a team came in a cup. To qualify for a championship is not a round.
  let cup = note.competition.get
  let finals = game.findFinals(cup)
  template stageOf(which: int): string = game.round(cup, which).name(shortStageForm)
  if note.event == reachedRound:
    if finals.isSome: "Qualified for the " & game.competitions[finals.get].name
    else: "Reached the $1 of the $2" % [game.round(cup, note.number).limit.stageOf,
                                       game.competitions[cup].name]
  elif finals.isSome: "Failed to qualify for the " & game.competitions[finals.get].name
  elif game.isFinal(note): "Lost the " & game.nameRound(cup, note.number, shortStageForm)
  else: "Knocked out of the $1 at $2" % [game.competitions[cup].name, note.number.stageOf]

func describe(game: Game; note: CareerNote; writesWrongPlaces: bool): string =
  ## What happened, in a sentence.
  template team: string = game.clubs[note.team.get].englishLongName
  template competition: string = game.competitions[note.competition.get].name
  case note.event
  of tookOver:
    "Appointed manager of " & team &
      (if note.competition.isSome: " ($1)" % game.competitions[note.competition.get].shortName
       else: "")
  of resigned: "Resigned as manager of " & team
  of dismissed: "Sacked as manager of " & team
  of reachedRound, leftCup: game.describeRound(note)
  of wonCompetition: "Won the " & competition
  of finishedLeague:
    "Finished $1 in $2" % [note.number.ordinal(writesWrongPlaces), competition]
  of wasPromoted: "Promoted to " & competition
  of wasRelegated: "Relegated to " & competition
  of soldPlayer: game.describeSale(note.deal)
  of signedPlayer: game.describeSigning(note.deal)
  of managerOfTheMonth: "Awarded $1 manager of the month" % competition
  of managerOfTheYear: "Awarded $1 manager of the year" % competition
  of earnedPoints: "Finished the season with $1 points" % $note.number
  of unusedEvent, secondUnusedEvent, thirdUnusedEvent: ""

func addTopics(page: var Page; shown: CareerTopic) =
  ## The buttons above and below the list.
  for i, bar in [topBar, lowerBar]:
    var tabs: seq[Tab]
    for topic, texts in topicTexts:
      if ord(topic) div topicsPerBar == i: tabs.add (ord(topic), texts)
    page.addTabs(bar, tabs, ord(shown))

func describeDay(date: Date): string =
  ## Such as `03.Aug.97`.
  align($date.day, 2, '0') & "." & shortMonthName(date.month) & "." & describeYear(date.year)

func addNotes(page: var Page; game: Game; career: CareerPage) =
  ## One line for each note, with a dashed line between two seasons, but no room for one before the
  ## last.
  page.addShade(listArea)
  let inner = listArea.inside(listMargin)
  let down = inner.down.split(notesPerPage + 2)
  let across = inner.across.split(listWeights)
  let first = (career.shown - 1) * notesPerPage
  var space = down[0].size div 2
  for i in 0 ..< min(notesPerPage, career.notes.len - first):
    let note = career.notes[first + i]
    if i in 1 .. notesPerPage - 2 and note.season != career.notes[first + i - 1].season:
      page.addDashes(inner.x, down[i].start + space + spaceBetweenSeasons div 2,
                     inner.x + inner.width - 1, cyan)
      space += spaceBetweenSeasons
    var columns: seq[Area]
    for part in across:
      columns.add area(part, Stretch(start: down[i].start + space, size: down[i].size))
    page.addButton(columns[0], [note.date.describeDay], none(int), style(small, cyan),
                   box(darkBlue))
    page.writeLeft(columns[1], " " & game.describe(note, career.writesWrongPlaces),
                   style(small, silver))
    let team = if note.team.isSome: game.clubs[note.team.get].englishLongName else: "No Club"
    page.writeLeft(columns[2], " " & team, style(small, gold))

func managerCareerPage*(lettering: Lettering; game: Game; career: CareerPage): Page =
  ## What a manager has done, in the colors of the team.
  let manager = game.managers[career.manager]
  let team = if manager.club.isSome: manager.club else: manager.nationalTeam
  result = newPage(lettering, managersPhoto)
  result.addTitle("Career Of " & manager.fullName,
                  if team.isSome: game.clubs[team.get].homeColors else: titleColors)
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if career.pageCount > 1: result.addPageCount(career.shown, career.pageCount)
  result.addTopics(career.topic)
  result.addNotes(game, career)
  result.addBottom(previousTarget, nextTarget)
