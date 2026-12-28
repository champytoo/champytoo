## Looking at the pages about competitions, their matches and their tables, and at the calendar of a
## team, where friendly matches are arranged: at those of a world and at the original's.

import std/[options, sequtils, sets]
import fixture_walks, known_runs, other_seasons, pairs, player, world_days
import filled_tables
import host/[computer, live_fixtures, processor]
import mode/front_office
import offices/[competition_info, competition_office, day_fixtures, day_results, doors,
                own_backstage, own_front_office, person_doors, own_people, team_fixtures,
                team_pages]
import original_saves/[game_reader, league_table_reader, original_memory]
import sim/games except Player
import ui/[competition_info, display, match_rules]
import world/game_store
import world/worlds except Player

type Visit* = object
  ## A look at the pages of a world and at the original's.
  days*: WorldDays
  doors*: Doors
  competitions: CompetitionOffice
  chance*: Random ## what is clicked

const
  competitionPageAt = 0x2FC94'u32
  dayPageAt = 0x3CF30'u32
  teamPageAt = 0x3E224'u32
  nextMatchesAt = 0x43874'u32
  rulesAt = 0x43A68'u32
  tablePageAt = 0x68750'u32
  nobody = -1 ## for the original
  (previousPage, nextPage) = (0, 1)
  mostPages = 20 ## that belong together

proc wasteNoLuck(computer: Computer) =
  ## The original draws a number that it does not use whenever a team is to be chosen.
  const (chooseTeamAt, randomNumber) = (0x753A0'u32, 0x1E3C8'u32)
  let isChoosing = new bool
  computer.onReaching(chooseTeamAt, proc (computer: Computer) = isChoosing[] = true)
  computer.onReaching(randomNumber, proc (computer: Computer) =
    if isChoosing[]: computer.returnFromRoutine
    isChoosing[] = false)

proc newVisit*(path: string; prepare: proc (memory: OriginalMemory) = nil): Visit =
  let days = newWorldDays(path, prepare)
  if not isAlone(): days.hosted.wasteNoLuck
  let (world, display, doors) = (days.world, days.display, days.newPhotoDoors)
  let backstage = world.newBackstage(display, doors)
  doors.openReport = proc (report: MatchReport) = backstage.showReport(report)
  doors.openSquad = proc (team: ClubId) = backstage.showTeam(team)
  doors.connect(newPeople(world, display))
  let front = world.newFrontOffice(newGameStore(newFolder()), display, doors)
  front.writesWrongPlaces = true
  doors.connectCompetitions(world, display, front, forgetsDutchDraw = true)
  Visit(days: days, doors: doors, chance: Random(state: 1998),
        competitions: world.newCompetitionOffice(display, doors))

template game*(visit: Visit): untyped = visit.days.world.game

proc turnPages(pages: Pair; where: string) =
  ## Look at each page of what is open, and leave it.
  for number in 1 .. mostPages:
    if not pages.port.has(nextPage): break
    let before = pages.port.pictureChecksum
    pages.press(nextPage, where & ", after page " & $number)
    if pages.port.pictureChecksum == before: break
  if pages.port.has(previousPage): pages.press(previousPage, where & ", back")
  pages.press(doneControl, where & ", the end")

func pick(pages: Pair; first, count: int): seq[int] =
  ## The controls of a kind that are there.
  pages.port.controlNumbers.filterIt(it in first ..< first + count)

proc lookAtDays*(pages: Pair; where: string) =
  ## Go to earlier and later days than the one that is open, and to a table.
  const (viewTable, earlierDate, laterDate) = (2, 3, 4)
  for button in [earlierDate, earlierDate, laterDate, viewTable]:
    if not pages.port.has(button): continue
    pages.press(button, where & ", " & $button)
    if button == viewTable: pages.press(doneControl, where & ", the table")
  pages.turnPages(where)

proc lookAt(pages: Pair; topic: CompetitionTopic; where: string) =
  ## Look at a page that the one of a competition leads to.
  pages.press(ord(topic), where)
  if pages.port.controlNumbers == @[doneControl]: pages.press(doneControl, where & ", nothing")
  elif topic == playerTables:
    for table in 0 .. 1:
      pages.press(table, where & ", " & $table)
      pages.turnPages(where & ", " & $table)
    pages.press(doneControl, where & ", the end")
  elif topic in {nextFixtures, lastResults}: pages.lookAtDays(where)
  elif topic == tables: pages.press(doneControl, where & ", the end")
  else: pages.turnPages(where)

proc readAbout*(visit: Visit; id: CompetitionId): set[CompetitionTopic] =
  ## Look at the page of a competition and at all that it leads to.
  let (doors, where) = (visit.doors, $visit.game.competitions[id].name)
  var seen = new set[CompetitionTopic]
  visit.days.comparePage(where, competitionPageAt, proc () = doors.openCompetition(id),
                         @[(eax, int(id))], proc (pages: Pair) =
    let numbers = pages.port.controlNumbers
    for topic in CompetitionTopic:
      if ord(topic) notin numbers: continue
      seen[].incl topic
      pages.lookAt(topic, where & ", " & $topic))
  seen[]

proc fillLeagues(memory: OriginalMemory) =
  ## Results for all, and in every second division other places that lead to playoffs.
  memory.fillIn(seed = 5, isOver = false)
  for league in memory.readGame.leagues:
    if not league.isPlayed: continue
    for number, division in league.divisions:
      if number mod 2 == 0: continue
      var table = memory.readTable(division)
      (table.goUp, table.playToGoUp, table.playToStay, table.goDown) = (0, 3, 2, 1)
      memory.writeTable(division, 0, table)

proc fillTables*(memory: OriginalMemory) =
  ## Results in all leagues and groups.
  memory.fillLeagues
  for stage in memory.readGame.listGroupStages: memory.fillGroups(stage, seed = int(stage))

proc walkTables(pages: Pair; where: string) =
  ## Press all that a table has, and go to the last of those that belong together and back.
  const
    (record, previousTable, nextTable, otherPart, firstPlace) = (1, 2, 3, 4, 10)
    (recordKinds, mostTables) = (3, 9)
  for i in 1 .. recordKinds: pages.press(record, where & ", record " & $i)
  pages.press(firstPlace + pages.port.controlNumbers.len mod 7, where & ", the way of a team")
  pages.press(doneControl, where & ", back")
  for button in [otherPart, otherPart, previousTable, nextTable, nextTable]:
    if pages.port.has(button): pages.press(button, where & ", " & $button)
  for i in 1 .. mostTables:
    if pages.port.has(nextTable): pages.press(nextTable, where & ", table " & $i)

proc openTable*(visit: Visit; competition: CompetitionId; team: Option[ClubId]) =
  let (doors, name) = (visit.doors, visit.game.competitions[competition].name)
  let club = if team.isSome: int(team.get) else: nobody
  visit.days.comparePage(name & ", " & $club, tablePageAt,
                         proc () = doors.openTable(competition, team),
                         @[(eax, int(competition)), (edx, club)],
                         proc (pages: Pair) = pages.walkTables(name))

proc openDay*(visit: Visit; wish: DayWish; walk: proc (pages: Pair)) =
  let (competitions, display, computer) = (visit.competitions, visit.days.display,
                                           visit.days.hosted)
  let registers = @[(eax, wish.date.day), (edx, wish.date.month),
                    (ebx, wish.date.year - firstYear),
                    (ecx, if wish.team.isSome: int(wish.team.get) else: nobody)]
  let stack = @[if wish.competition.isSome: int(wish.competition.get) else: nobody,
                ord(wish.canChangeDate)]
  visit.days.walkStep("the matches of " & $wish.date,
    hosted = proc () = discard computer.call(dayPageAt, registers, stack),
    own = proc () =
      var seen: HashSet[ClubId]
      competitions.fixtures.showDay(display, wish, seen), walk)
  visit.days.compareWorlds("the matches of " & $wish.date)

proc wantSome*(pages: Pair; where: string) =
  ## Ask to be shown some matches, but one of them no longer.
  const toBeShown = 30
  let choices = pages.pick(toBeShown, 20)
  for number in choices[0 .. min(2, choices.high)] & choices[0 .. min(0, choices.high)]:
    pages.press(number, where & ", to be shown")
  pages.lookAtDays(where)

proc readReports*(pages: Pair; first: int; where: string) =
  ## Look at the first matches on the page that are over.
  for number in pages.pick(first, 20)[0 .. min(1, pages.pick(first, 20).high)]:
    pages.press(number, where & ", report " & $number)
    pages.press(doneControl, where & ", after the report")

proc openMatches*(visit: Visit; name: string; walk: proc (pages: Pair)) =
  ## The calendar of a team.
  let (days, team) = (visit.days, visit.game.findTeam(name))
  let (competitions, display) = (visit.competitions, days.display)
  days.comparePage("the matches of " & name, teamPageAt,
                   proc () = competitions.fixtures.showTeamFixtures(display, team),
                   @[(eax, int(team))], walk)

const
  # On the calendar of a team:
  (homeButton, awayButton, cancelButton*, playedButton*, seasonButton*) = (1, 2, 3, 4, 5)
  (previousDays*, nextDays*) = (6, 7)
  (opponentName, matchReport*, offeredMatch) = (10, 30, 50) ## the first control of these kinds
  daysOnPage = 15
  (noButton, yesButton) = (0, 1)

proc arrange*(pages: Pair; chance: var Random; number: int): bool =
  ## Try to arrange a friendly match with some team, or with one that another person leads.
  const (teamsOnPage, rivals, pagesAhead) = (45, [0, 1], 5)
  let where = "friendly match " & $number
  let opponent = if number mod 4 == 0: rivals[chance.below(rivals.len)]
                 else: chance.below(teamsOnPage)
  pages.press((if chance.below(2) == 0: homeButton else: awayButton), where)
  pages.press((if number == 3: doneControl else: opponent), where & ", chosen")
  for i in 1 .. chance.below(pagesAhead): pages.press(nextDays, where & ", later")
  let days = pages.pick(offeredMatch, daysOnPage)
  if days.len == 0: return false
  pages.press(days[chance.below(days.len)], where & ", offered")
  while not pages.port.has(seasonButton):
    pages.press((if chance.below(4) > 0: yesButton else: noButton), where & ", answered")
  true

proc callOff*(pages: Pair; chance: var Random; number: int) =
  ## Try to call off some match, friendly or not.
  const pagesAhead = 5
  let where = "call-off " & $number
  for i in 1 .. pagesAhead: pages.press(previousDays, where & ", back")
  for i in 1 .. chance.below(pagesAhead): pages.press(nextDays, where & ", later")
  pages.press(cancelButton, where)
  let named = pages.pick(opponentName, daysOnPage)
  if named.len == 0: return
  pages.press(named[chance.below(named.len)], where & ", chosen")
  while not pages.port.has(seasonButton):
    pages.press((if pages.port.has(yesButton): yesButton else: doneControl), where & ", sure")

proc forgetAnnouncements*(memory: OriginalMemory) =
  ## Let nobody have heard yet when any match is.
  var date = seasonStart.dateIn(memory.readGame.season)
  while not date.isEndOfSeason:
    for fixture in memory.readFixtures(date):
      var forgotten = fixture
      forgotten.isAnnounced = false
      memory.changeFixture(forgotten)
    date = date.dayAfter

proc tellNextMatches*(visit: Visit): int =
  ## Returns how many people were told.
  let (competitions, display) = (visit.competitions, visit.days.display)
  visit.days.compareStep("the next matches", nextMatchesAt,
                         proc () = competitions.fixtures.tellNextMatches(display))

proc showRules*(visit: Visit; id: CompetitionId; round: int) =
  let (computer, world, display) = (visit.days.hosted, visit.days.world, visit.days.display)
  visit.days.doStep("the rules of " & $id & ", " & $round,
    hosted = proc () = discard computer.call(rulesAt, {eax: int(id), edx: round}),
    own = proc () = display.tell(Message(competition: some(id), title: "Match Rules",
                                         text: world.game.describeRules(id, round))))
