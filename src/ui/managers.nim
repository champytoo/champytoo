## The pages about managers: what each has done, who is best, and which of them is playing.

import std/[options, sequtils, strutils]
import ../sim/games
import ../sim/managers/[career_notes, manager_tables]
import ../sim/players/careers
import ../sim/transfers/transfers
import display, languages, list_pages, list_pages, menus, names, notices, page, page_parts, wording

# --- Manager career ---
# The page about what a manager has done.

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
  (previousNotes*, nextNotes*) = (20, 21)

  notesPerPage = 15
  notesArea = area(10, 99, 621, 312)
  listMargin = 2
  noteWeights = [2, 8, 4]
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
  page.addShade(notesArea)
  let inner = notesArea.inside(listMargin)
  let down = inner.down.split(notesPerPage + 2)
  let across = inner.across.split(noteWeights)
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
  result.addBottom(previousNotes, nextNotes)

# --- Manager tables ---
# The tables of managers: the best known, those with most points, and those who may lose their job.

const
  tableNames: array[ManagerTableKind, Text] = [
    english"Overall Reputations", english"Performance Points", english"Job News"]
  tableTitle = english"Manager Table"
  tableArea = area(20, 120, 601, 301)
  tableWeights = [2, 10, 7, 3]
  firstManagerTarget = 10
  firstClubTarget = firstManagerTarget + rowsPerPage

func describeReputation(reputation: int): string =
  if reputation >= 175: tr("Superb", context = "the reputation of a manager")
  elif reputation >= 150: tr("Very Good", context = "the reputation of a manager")
  elif reputation >= 125: tr("Good", context = "the reputation of a manager")
  elif reputation >= 75: tr("Ok", context = "the reputation of a manager")
  elif reputation >= 0: tr("None", context = "the reputation of a manager")
  else: ""

func describe(kind: ManagerTableKind; row: TableRow): string =
  ## What the last column says.
  case kind
  of byReputation: describeReputation(row.value)
  of byPoints: $row.value
  of byDanger:
    if row.manager.isNone: tr("Available", context = "the job of a manager")
    elif row.value > 0: tr("V.Insecure", context = "the job of a manager")
    else: tr("Insecure", context = "the job of a manager")

func describeClub(game: Game; row: TableRow): string =
  ## Where a manager is, which can be two teams.
  template name(team: Option[ClubId]): string =
    if team.isSome: game.clubs[team.get].englishShortName else: ""
  if row.club.isNone and row.nationalTeam.isNone: return tr"No Club"
  let separator = if row.club.isSome and row.nationalTeam.isSome: "/" else: ""
  row.club.name & separator & row.nationalTeam.name

func addRow(page: var Page; game: Game; kind: ManagerTableKind; row: TableRow; place: string;
            line: int; columns: seq[Area]) =
  ## One manager or job.
  page.addButton(columns[0], [place], none(int), style(small, cyan), box(darkBlue))
  let manager = row.manager
  if manager.isSome:
    page.targets.add Target(number: firstManagerTarget + line, area: columns[1], manager: manager)
  let color = if manager.isNone: gold
              elif game.managers[manager.get].human.isSome: softYellow
              else: silver
  page.writeLeft(columns[1], " " & (if manager.isSome: game.managers[manager.get].fullName
                                    else: tr"No Manager"), style(large, color))
  let club = if row.club.isSome: row.club else: row.nationalTeam
  if club.isSome: page.addTarget(firstClubTarget + line, columns[2], club = club)
  page.writeLeft(columns[2], " " & game.describeClub(row), style(medium, lightCyan))
  page.addButton(columns[3], [kind.describe(row)], none(int),
                 style(if kind == byPoints: small else: tiny, black), box(gray))

func managerTablePage*(lettering: Lettering; game: Game; kind: ManagerTableKind;
                       rows: seq[TableRow]; shown, count: int; writesWrongPlaces = false): Page =
  ## One of the `count` pages of a table.
  result = newPage(lettering, managersPhoto)
  result.addTitle(tableTitle.tr)
  result.addSubtitle(tableNames[kind].tr)
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if count > 1: result.addPageCount(shown, count)
  result.addShade(tableArea)
  let inner = tableArea.inside(listMargin)
  let down = inner.down.split(rowsPerPage + 1)
  let across = inner.across.split(tableWeights)
  let first = (shown - 1) * rowsPerPage
  for line in 0 ..< min(rowsPerPage, rows.len - first):
    let row = Stretch(start: down[line].start + down[0].size div 2, size: down[line].size)
    var columns: seq[Area]
    for part in across: columns.add area(part, row)
    let place = (first + line + 1).ordinal(isWrongFrom111 = writesWrongPlaces)
    result.addRow(game, kind, rows[first + line], place, line, columns)
  result.addBottom(previousTarget, nextTarget)

func emptyTable*(kind: ManagerTableKind): Message =
  Message(heading: tableTitle.tr, title: tableNames[kind].tr, text: tr"No table to view",
          isLine: true)

# --- Manager choice ---
# The page where one of the people who play is chosen.

const
  (previousPeople*, nextPeople*) = (97, 98)
  peopleRows = 15
  columns = 3
  peopleArea = area(20, 90, 601, 331)
  peoplePerPage* = peopleRows * columns

func managerChoicePage*(lettering: Lettering; game: Game; pages: Pages): Page =
  ## A list of everybody who plays. The first target of a page is that of the first person there.
  result = newPage(lettering, managersPhoto)
  result.addTitle(tr"Select Manager")
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if pages.count > 1:
    result.addPageCount(pages.shown, pages.count)
    result.addBottom(previousPeople, nextPeople)
  else: result.addDone
  result.addShade(peopleArea)
  let inner = peopleArea.inside(listMargin)
  let (across, down) = (inner.across.split(columns), inner.down.split(peopleRows + 1))
  for i, number in toSeq(pages.rowsShown(game.humans.len, peoplePerPage)):
    let line = down[i mod peopleRows]
    let place = area(across[i div peopleRows],
                     Stretch(start: line.start + down[0].size div 2, size: line.size))
    let manager = game.managers[game.humans[HumanId(number)].manager]
    result.addTarget(i, place)
    result.writeLeft(place, manager.fullName, style(large, softYellow))

# --- Hall of fame ---
# The best managers of all games on this computer.

const
  fameRows = 15
  fameWeights = [3, 10, 7, 4] ## of the columns in each half

func hallOfFamePage*(lettering: Lettering; game: Game; best: seq[BestManager]): Page =
  ## Two columns of managers, each with a club and points.
  result = newPage(lettering, anyPhoto)
  result.addTitle(gameName)
  result.addSubtitle(tr"Hall Of Fame")
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  result.addShade(tableArea)
  let inner = tableArea.inside(listMargin)
  let across = inner.across.split(@fameWeights & @fameWeights)
  let down = inner.down.split(fameRows + 1)
  for i, manager in best:
    let (line, half) = (down[i mod fameRows], i div fameRows * fameWeights.len)
    let row = Stretch(start: line.start + down[0].size div 2, size: line.size)
    func column(number: int): Area = area(across[half + number], row)
    result.addButton(column(0), [ordinal(i + 1)], none(int), style(tiny, cyan), box(darkBlue))
    result.writeLeft(column(1), " " & manager.name, style(small, gold))
    result.writeLeft(column(2), " " & manager.club, style(small, lightCyan))
    result.addButton(column(3), [$manager.points], none(int), style(tiny, black), box(gray))
  result.addDone
