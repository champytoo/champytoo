## Looking at the pages about competitions, with tables that chance has filled in.

import std/[options, random, sequtils, sets]
import known_runs, original_alone, pairs, player, prepared_teams, states, world_days
import ../host/[addresses, computer, live_competitions, processor]
import original_saves/[competition_reader, game_reader, original_memory]
import play/[doors, whole_game]
import play/competitions/[competition_pages, organizer]
import play/days/everybody
import play/matches/[fixtures, match_day]
import play/menus/menus
import play/teams/[opened_pages, team_pages]
import sim/lists
import sim/competitions/tables
import ui/[competition_info, display, tactics]
import world/game_store
import sim/games except Player
import world/worlds except Player

export live_competitions, tables

# --- Filled tables ---
# Tables with results that chance has made up, for tests.

const
  expectedPlacesAt = 0xA6'u32
  groupSize* = 4
  teamsLeftAt = 0x5D0'u32 ## in a competition
  competitionsAt = 0x172D08'u32
  competitionSize = 0x7D4

func isNear(random: var Rand; share: int): bool = random.rand(99) < share

proc drawBalance(random: var Rand; matches: int): Balance =
  ## The matches of a team at home, or away.
  result.won = random.rand(matches)
  result.drawn = random.rand(matches - result.won)
  result.lost = matches - result.won - result.drawn
  result.scored = random.rand(10 .. 12)
  result.conceded = random.rand(10 .. 12)

proc fillIn*(memory: OriginalMemory; seed: int; isOver: bool) =
  ## Give all leagues results that leave few things certain, or all of them. Many clubs have the
  ## same points.
  var random = initRand(seed)
  let game = memory.readGame
  for league in game.leagues:
    if not league.isPlayed: continue
    for division in league.divisions:
      var table = memory.readTable(division)
      let spread = random.sample([2, 5, 30])
      for i, line in table.lines.mpairs:
        line.fate = if random.isNear(20): undecidedYet.after(random.rand(ord(high(Fate))))
                    else: undecidedYet
        line.played = if isOver: table.matches else: table.matches - random.rand(3)
        line.points = max(0, 80 - i * spread div 3 - random.rand(spread))
        line.mutualPoints = 0
        for matches in 1 .. table.matches:
          line.positions[matches] = if matches > line.played: 0
                                    else: random.rand(1 .. table.lines.len)
        line.home = random.drawBalance(line.played div 2)
        line.away = random.drawBalance(line.played - line.played div 2)
        memory.write(line.club.placeOf.address + expectedPlacesAt + uint32(division),
                     int8(random.rand(1 .. table.lines.len)))
      table.news = newResults
      memory.writeTable(division, 0, table)

func listGroupStages*(game: Game): seq[CompetitionId] =
  ## The competitions with groups that are no leagues.
  let divisions = game.leagues.mapIt(it.divisions).concat
  result = @[]
  for id in game.competitions.ids:
    if game.competitions[id].groups > 0 and id notin divisions: result.add id

proc drawTeams(random: var Rand; game: Game; count: int): seq[ClubId] =
  ## The teams of the people who play, and others.
  for manager in game.managers.items:
    if manager.human.isNone: continue
    for team in [manager.club, manager.nationalTeam]:
      if team.isSome and team.get notin result and game.clubs[team.get].nation.isSome:
        result.add team.get
  random.shuffle(result)
  while result.len < count:
    let team = ClubId(random.rand(game.clubs.len - 1))
    if team notin result and game.clubs[team].nation.isSome: result.add team

proc fillGroups*(memory: OriginalMemory; stage: CompetitionId; seed: int) =
  ## Put teams into all groups, those of the people who play into the first, with other hopes each
  ## time.
  var random = initRand(seed)
  let game = memory.readGame
  let teams = random.drawTeams(game, groupSize * game.competitions[stage].groups)
  for group in 0 ..< game.competitions[stage].groups:
    var table = memory.readTable(stage, group)
    table.lines.setLen(groupSize)
    for i, line in table.lines.mpairs:
      line = Standing(club: teams[group * groupSize + i])
      memory.write(line.club.placeOf.address + expectedPlacesAt + uint32(stage),
                   int8(random.rand(groupSize)))
    memory.writeTable(stage, group, table)
  memory.write((competitionsAt + uint32(int(stage) * competitionSize)).listed + teamsLeftAt,
               random.sample([2'u8, 4, 8, 16, 32, 64]))

# --- Competition visits ---
# Looking at the pages about competitions, their matches and their tables, and at the calendar of a
# team, where friendly matches are arranged: at those of a world and at the original's.

type Visit* = object
  ## A look at the pages of a world and at the original's.
  days*: WorldDays
  doors*: Doors
  organizer: Organizer
  chance*: Random ## what is clicked

const
  dayPageAt = 0x3CF30'u32
  teamPageAt = 0x3E224'u32
  rulesAt = 0x43A68'u32
  tablePageAt = 0x68750'u32
  nobody = -1 ## for the original
  (previousPage, nextPage) = (0, 1)
  firstClub = 2 ## in the tables of clubs
  mostPages = 20 ## that belong together

proc newVisit*(path: string; prepare: proc (memory: OriginalMemory) = nil): Visit =
  let days = newWorldDays(path, prepare)
  if not isAlone(): days.hosted.wasteNoLuck
  let (world, display, doors) = (days.world, days.display, days.newPhotoDoors)
  let teamPages = world.newTeamPages(display, doors, {changedByLooking})
  doors.openReport = proc (report: MatchReport) = teamPages.showReport(report)
  doors.openSquad = proc (team: ClubId) = teamPages.showTeam(team)
  doors.connect(newPeople(world, display, {changedByLooking}))
  let menus = world.newMenus(newGameStore(newFolder()), display, doors,
                             {wrongPlaceEndings, changedByLooking})
  doors.connectCompetitions(world, display, menus, forgetsDutchDraw = true)
  days.openBy(doors)
  Visit(days: days, doors: doors, chance: Random(state: 1998),
        organizer: world.newOrganizer(display, doors, {changedByLooking}))

template game*(visit: Visit): untyped = visit.days.world.game

proc turnPages(pages: Pair; where: string) =
  ## Look at each page of what is open, and leave it.
  for number in 1 .. mostPages:
    if not pages.ours.has(nextPage): break
    let before = pages.ours.pictureChecksum
    pages.press(nextPage, where & ", after page " & $number)
    if pages.ours.pictureChecksum == before: break
  if pages.ours.has(previousPage): pages.press(previousPage, where & ", back")
  pages.press(doneControl, where & ", the end")

func pick(pages: Pair; first, count: int): seq[int] =
  ## The controls of a kind that are there.
  pages.ours.controlNumbers.filterIt(it in first ..< first + count)

proc lookAtDays*(pages: Pair; where: string) =
  ## Go to earlier and later days than the one that is open, and to a table.
  const (viewTable, earlierDate, laterDate) = (2, 3, 4)
  for button in [earlierDate, earlierDate, laterDate, viewTable]:
    if not pages.ours.has(button): continue
    pages.press(button, where & ", " & $button)
    if button == viewTable: pages.press(doneControl, where & ", the table")
  pages.turnPages(where)

proc lookAt(pages: Pair; topic: CompetitionTopic; where: string) =
  ## Look at a page that the one of a competition leads to.
  pages.press(ord(topic), where)
  if pages.ours.controlNumbers == @[doneControl]: pages.press(doneControl, where & ", nothing")
  elif topic == playerTables:
    for table in 0 .. 1:
      pages.press(table, where & ", " & $table)
      pages.turnPages(where & ", " & $table)
    pages.press(doneControl, where & ", the end")
  elif topic in {nextFixtures, lastResults}: pages.lookAtDays(where)
  elif topic == CompetitionTopic.tables: pages.press(doneControl, where & ", the end")
  elif topic == teamForm:
    pages.press(firstClub, where & ", a club")
    pages.press(doneControl, where & ", back from the club")
    pages.turnPages(where)
  else: pages.turnPages(where)

proc readAbout*(visit: Visit; id: CompetitionId): set[CompetitionTopic] =
  ## Look at the page of a competition and at all that it leads to.
  let (doors, where) = (visit.doors, $visit.game.competitions[id].name)
  var seen = new set[CompetitionTopic]
  visit.days.comparePage(where, competitionPageAt, proc () = doors.openCompetition(id),
                         @[(eax, int(id))], proc (pages: Pair) =
    let numbers = pages.ours.controlNumbers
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
  pages.press(firstPlace + pages.ours.controlNumbers.len mod 7, where & ", the way of a team")
  pages.press(doneControl, where & ", back")
  for button in [otherPart, otherPart, previousTable, nextTable, nextTable]:
    if pages.ours.has(button): pages.press(button, where & ", " & $button)
  for i in 1 .. mostTables:
    if pages.ours.has(nextTable): pages.press(nextTable, where & ", table " & $i)

proc openTable*(visit: Visit; competition: CompetitionId; team: Option[ClubId]) =
  let (doors, name) = (visit.doors, visit.game.competitions[competition].name)
  let club = if team.isSome: int(team.get) else: nobody
  visit.days.comparePage(name & ", " & $club, tablePageAt,
                         proc () = doors.openTable(competition, team),
                         @[(eax, int(competition)), (edx, club)],
                         proc (pages: Pair) = pages.walkTables(name))

proc openDay*(visit: Visit; wish: DayWish; walk: proc (pages: Pair)) =
  let (organizer, computer) = (visit.organizer, visit.days.hosted)
  let registers = @[(eax, wish.date.day), (edx, wish.date.month),
                    (ebx, wish.date.year - firstYear),
                    (ecx, if wish.team.isSome: int(wish.team.get) else: nobody)]
  let stack = @[if wish.competition.isSome: int(wish.competition.get) else: nobody,
                ord(wish.canChangeDate)]
  visit.days.walkStep("the matches of " & $wish.date,
    hosted = proc () = discard computer.call(dayPageAt, registers, stack),
    own = proc () =
      var seen: HashSet[ClubId]
      organizer.planner.showDay(wish, seen), walk)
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
  let organizer = visit.organizer
  days.comparePage("the matches of " & name, teamPageAt,
                   proc () = organizer.planner.showTeamFixtures(team),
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
  while not pages.ours.has(seasonButton):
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
  while not pages.ours.has(seasonButton):
    pages.press((if pages.ours.has(yesButton): yesButton else: doneControl), where & ", sure")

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
  let organizer = visit.organizer
  visit.days.compareStep("the next matches", tellNextMatchesAt,
                         proc () = organizer.planner.tellNextMatches)

proc showRules*(visit: Visit; id: CompetitionId; round: int) =
  let (computer, world, display) = (visit.days.hosted, visit.days.world, visit.days.display)
  visit.days.doStep("the rules of " & $id & ", " & $round,
    hosted = proc () = discard computer.call(rulesAt, {eax: int(id), edx: round}),
    own = proc () = display.tell(Message(competition: some(id), title: "Match Rules",
                                         text: world.game.describeRules(id, round))))
