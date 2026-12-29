## The page about what a manager has done.

import std/[options, strutils]
import ../sim/games
import ../sim/managers/career_notes
import ../sim/players/careers
import ../sim/transfers/transfers
import bars, languages, main_menu, money, months, names, page, round_names, wording

type CareerPage* = object
  ## What the page shows.
  manager*: ManagerId
  topic*: CareerTopic
  notes*: seq[CareerNote] ## all about this topic, the latest first
  shown*: int ## the number of the page, from 1
  writesWrongPlaces*: bool ## `111st` and the like, as the original does

const
  topicTexts: array[CareerTopic, Text] = [
    english"Entire Career", english"Job Changes", english"Competition Progress",
    english"Competitions Won", english"Final League Positions",
    english"Promotions & Relegations", english"Players Sold", english"Players Signed",
    english"Manager Awards", english"Performance Points"]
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
  let (player, club) = (deal.fullName, game.clubs[deal.club].englishShortName)
  case deal.arrival.kind
  of onLoan: tr("Loaned out {player} to {club}", player = player, club = club)
  of withoutFee: tr("Released {player} on a free transfer", player = player)
  of unlisted, listed, onRequest, contractEnding, asPlayerManager:
    tr("Sold {player} to {club} for {fee}", player = player, club = club,
       fee = deal.arrival.describeFee)

func describeSigning(game: Game; deal: Deal): string =
  let (player, club) = (deal.fullName, game.clubs[deal.club].englishShortName)
  case deal.arrival.kind
  of onLoan: tr("Loaned in {player} from {club}", player = player, club = club)
  of withoutFee: tr("Signed {player} on a free transfer", player = player)
  of unlisted, listed, onRequest, contractEnding, asPlayerManager:
    tr("Signed {player} from {club} for {fee}", player = player, club = club,
       fee = deal.arrival.describeFee)

func describeRound(game: Game; note: CareerNote): string =
  ## How far a team came in a cup. To qualify for a championship is not a round.
  let cup = note.competition.get
  let finals = game.findFinals(cup)
  template stageOf(which: int): string = game.round(cup, which).name(shortStageForm)
  let name = game.competitions[finals.get(cup)].name
  if note.event == reachedRound:
    if finals.isSome: tr("Qualified for the {competition}", competition = name)
    else: tr("Reached the {round} of the {competition}", competition = name,
             round = game.round(cup, note.number).limit.stageOf)
  elif finals.isSome: tr("Failed to qualify for the {competition}", competition = name)
  elif game.isFinal(note):
    tr("Lost the {final}", final = game.nameRound(cup, note.number, shortStageForm))
  else: tr("Knocked out of the {competition} at {round}", competition = name,
           round = note.number.stageOf)

func describe(game: Game; note: CareerNote; writesWrongPlaces: bool): string =
  ## What happened, in a sentence.
  template team: string = game.clubs[note.team.get].englishLongName
  template competition: string = game.competitions[note.competition.get].name
  case note.event
  of tookOver:
    if note.competition.isNone: tr("Appointed manager of {team}", team = team)
    else: tr("Appointed manager of {team} ({division})", team = team,
             division = game.competitions[note.competition.get].shortName)
  of resigned: tr("Resigned as manager of {team}", team = team)
  of dismissed: tr("Sacked as manager of {team}", team = team)
  of reachedRound, leftCup: game.describeRound(note)
  of wonCompetition: tr("Won the {competition}", competition = competition)
  of finishedLeague:
    tr("Finished {place} in {division}", place = note.number.ordinal(writesWrongPlaces),
       division = competition)
  of wasPromoted: tr("Promoted to {division}", division = competition)
  of wasRelegated: tr("Relegated to {division}", division = competition)
  of soldPlayer: game.describeSale(note.deal)
  of signedPlayer: game.describeSigning(note.deal)
  of managerOfTheMonth: tr("Awarded {division} manager of the month", division = competition)
  of managerOfTheYear: tr("Awarded {division} manager of the year", division = competition)
  of earnedPoints: trCount(note.number, "Finished the season with {count} points",
                           "Finished the season with {count} points")
  of unusedEvent, secondUnusedEvent, thirdUnusedEvent: ""

func addTopics(page: var Page; shown: CareerTopic) =
  ## The buttons above and below the list.
  for i, bar in [topBar, lowerBar]:
    var tabs: seq[Tab]
    for topic, text in topicTexts:
      if ord(topic) div topicsPerBar == i: tabs.add (ord(topic), text.tr.inRows)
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
    let team = if note.team.isSome: game.clubs[note.team.get].englishLongName else: tr"No Club"
    page.writeLeft(columns[2], " " & team, style(small, gold))

func managerCareerPage*(lettering: Lettering; game: Game; career: CareerPage): Page =
  ## What a manager has done, in the colors of the team.
  let manager = game.managers[career.manager]
  let team = if manager.club.isSome: manager.club else: manager.nationalTeam
  result = newPage(lettering, managersPhoto)
  result.addTitle(tr("Career Of {manager}", manager = manager.fullName),
                  if team.isSome: game.clubs[team.get].homeColors else: titleColors)
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if career.pageCount > 1: result.addPageCount(career.shown, career.pageCount)
  result.addTopics(career.topic)
  result.addNotes(game, career)
  result.addBottom(previousTarget, nextTarget)
