## The hosted competitions beside those of a world, day after day, with results made up by chance.

import std/[options, sequtils]
import host/[computer, guest_memory, hosted_world, live_fixtures, live_game, live_random,
             original_competition_office, page_display, processor]
import mode/[competition_office, competitions_today, fixture_office, league_days]
import offices/[doors, own_competition_office]
import sim/[cup_draws, playoffs, random]
import sim/games except Player
import ui/[display, page]
import world/differences
import world/worlds except Player
import cup_days, leagues, lucky_display, offices, pairs
from player import doneControl

type
  Contest* = ref object
    ## Both offices with their displays, and the results so far.
    offices*: Offices
    hosted*, own*: CompetitionOffice
    first*, second*: Display
    results: Random
    pagesRead*: int ## that people were shown
  Work* = proc (office: CompetitionOffice; display: Display) {.gcsafe.}

const
  playTodayAt = 0x31EE0'u32
  orderTablesAt = 0x6A028'u32
  losersAt = [0x5CB'u32, 0x5CD] ## in a competition
  mostGoals = 4
  capsStep = 40

proc newPrizeDoors*(world: World; screen: Computer): Doors =
  ## What the world has nobody for yet is left to the computer that shows its pages.
  result = newDoors()
  let elsewhere = screen.newCompetitionOffice
  template payFor(team: ClubId; action: untyped) =
    ## The luck in it is that of the photo with the news.
    let before = screen.memory.readClub(team).accounts[prizeMoney]
    screen.memory.writeRandom(world.random)
    elsewhere.begin
    action
    world.random = screen.memory.readRandom
    world.game.clubs[team].accounts[prizeMoney] +=
      screen.memory.readClub(team).accounts[prizeMoney] - before
  result.payPrize = proc (team: ClubId; competition: CompetitionId; round: int) =
    payFor(team): elsewhere.fixtures.payPrize(team, competition, round)
  result.payForPlace = proc (team: ClubId; amount: float; competition: CompetitionId;
                             place: int) =
    payFor(team): elsewhere.payForPlace(team, amount, competition, place)
  result.showPhoto = proc (files: seq[string]) = elsewhere.choosePhoto(Photo(file: files[0]))

proc addCaps*(memory: GuestMemory) =
  ## Some players have played for their countries, which is forgotten when new qualifiers begin.
  for number in countup(0, memory.countPlayers - 1, capsStep):
    var player = memory.readPlayer(PlayerId(number))
    player.nationalSeason.games = 3
    memory.writePlayer(PlayerId(number), player)

proc newContest*(path: string; seed = 1; prepare: proc (memory: GuestMemory) = nil): Contest =
  let offices = newOffices(path, prepare, hosted = originalOnly)
  offices.hosted.silencePrinting
  let (hosted, second) = (offices.hosted.newCompetitionOffice,
                          newLuckyDisplay(offices.screen, offices.world))
  let doors = offices.world.newPrizeDoors(offices.screen)
  Contest(offices: offices, hosted: hosted, first: offices.hosted.newHostDisplay, second: second,
          own: offices.world.newCompetitionOffice(second, doors),
          results: Random(state: uint32(seed)))

proc doBoth*(contest: Contest; where: string; hosted, own: proc () {.gcsafe.}) =
  ## Let each office do something, and read all pages.
  var answer = contest.offices.doBoth(where, hosted, own)
  while answer.isNone:
    inc contest.pagesRead
    answer = contest.offices.pages.press(doneControl, where)

proc doBoth*(contest: Contest; where: string; work: Work) =
  ## The same if both do it in the same way.
  contest.doBoth(where, own = proc () = work(contest.own, contest.second), hosted = proc () =
    contest.hosted.begin
    work(contest.hosted, contest.first))

proc compare*(contest: Contest; where: string) =
  ## The two games are the same now, their luck too.
  let difference = findDifference(contest.offices.hosted.readWorld, contest.offices.world)
  if difference != "": raise newException(Mismatch, where & difference)

proc goTo*(contest: Contest; date: Date) =
  for computer in [contest.offices.hosted, contest.offices.screen]: computer.memory.setToday(date)
  template game: untyped = contest.offices.world.game
  (game.today, game.weekday) = (some(date), date.weekday)

proc noteLoser(contest: Contest; cup: CompetitionId; team: ClubId) =
  ## Matches do that. There is room for two.
  if contest.offices.world.campaigns[cup].losers.len == losersAt.len: return
  let place = losersAt[contest.offices.world.campaigns[cup].losers.len]
  contest.offices.hosted.memory.write(cup.placeOf.address + place, int16(team))
  contest.offices.world.campaigns[cup].losers.add team

func note(line: var Standing; side: MatchSide; own, others, pointsPerWin: int) =
  ## A team has played one more match.
  template balance: untyped = (if side == homeSide: line.home else: line.away)
  var result = Balance(scored: own, conceded: others)
  if own > others: result.won = 1
  elif own == others: result.drawn = 1
  else: result.lost = 1
  if side == homeSide: line.home = line.home + result else: line.away = line.away + result
  inc line.played
  line.points += result.won * pointsPerWin + result.drawn

proc noteInTable(office: CompetitionOffice; fixture: Fixture; group: int) =
  var table = office.readTable(fixture.competition, group)
  for line in table.lines.mitems:
    for side, team in fixture.teams:
      if line.club == team:
        line.note(side, fixture.goals[side], fixture.goals[side.other], table.pointsPerWin)
  table.news = newResults
  office.storeTable(fixture.competition, group, table)

proc noteInDraw(office: CompetitionOffice; fixture: Fixture; winner, loser: ClubId) =
  ## The winner is alone at home in the tie then. Where there are no ties, but only a list of
  ## teams, the winner gets the better one of the two places.
  let cup = fixture.competition
  var ties = office.readTies(cup)
  for tie in ties.mitems:
    if tie.home.team in [some(winner), some(loser)] and
        tie.away.team in [some(winner), some(loser)]:
      tie = Tie(home: Contender(team: some(winner)), isArranged: tie.isArranged)
      office.storeTies(cup, ties)
      return
  var places: seq[int]
  let contenders = office.readContenders(cup)
  for i, contender in contenders:
    if contender.team in [some(winner), some(loser)]: places.add i
  if places.len < 2 or places[0] >= ties.len or places[1] >= ties.len: return
  ties[places[0]].home.team = some(winner)
  ties[places[1]].home.team = some(loser)
  office.storeTies(cup, ties)

proc sendToOtherCup(office: CompetitionOffice; cup: CompetitionId; loser: ClubId) =
  ## Those who lose early in the Champions League go on in the UEFA Cup.
  const lateEntry = 2
  let other = office.game.famous[uefaCup]
  if cup == office.game.famous[championsLeague] and
      office.game.competitions[other].currentRound == lateEntry: office.addEntrant(other, loser)

func makeEven(goals: var array[MatchSide, int]) =
  ## The home team wins. If all do, all have the same points in the end, also against each other.
  goals[homeSide] = max(goals[homeSide], goals[awaySide] + 1)

func isEven(contest: Contest; competition: CompetitionId): bool =
  ## Is it a league with matches between two that cannot be told apart? By chance they are rare.
  template game: untyped = contest.offices.world.game
  game.competitions[competition].kind == league and
    deciderPlans.anyIt(game.famous[it.league] == competition)

proc playMatches*(contest: Contest) =
  ## Chance decides how the matches of today end, but not those between two others.
  template world: untyped = contest.offices.world
  let today = world.game.today.get
  for planned in world.calendar.fixturesOn(today):
    var fixture = planned
    let competition = world.game.competitions[fixture.competition]
    for goals in fixture.goals.mitems: goals = contest.results.below(mostGoals)
    if contest.isEven(fixture.competition): fixture.goals.makeEven
    let isInTable = world.campaigns[fixture.competition].findPlace(fixture.teams[homeSide])
    let isLeague = isInTable.isSome and (competition.kind == league or
      competition.currentRound < competition.rounds.len and
      competition.rounds[competition.currentRound].isInGroups)
    if not isLeague and fixture.goals[homeSide] == fixture.goals[awaySide]:
      inc fixture.goals[homeSide]
    fixture.isPlayed = true
    let winner = if fixture.goals[homeSide] > fixture.goals[awaySide]: homeSide else: awaySide
    let isFirstLeg = fixture.round < competition.rounds.len and
      competition.rounds[fixture.round].leg == firstLeg
    contest.offices.hosted.memory.storeResult(fixture)
    world.calendar.change(fixture)
    for office in [contest.hosted, contest.own]:
      office.begin
      if isLeague: office.noteInTable(fixture, isInTable.get.group)
      elif not isFirstLeg:
        office.noteInDraw(fixture, fixture.teams[winner], fixture.teams[winner.other])
        office.sendToOtherCup(fixture.competition, fixture.teams[winner.other])
    if not isLeague and competition.kind == international and not isFirstLeg:
      contest.noteLoser(fixture.competition, fixture.teams[winner.other])

proc letCompetitionsGoOn*(contest: Contest) =
  let (own, second, computer) = (contest.own, contest.second, contest.offices.hosted)
  contest.doBoth("competitions on " & $contest.offices.world.game.today.get,
                 hosted = proc () = discard computer.call(playTodayAt, noRegisters),
                 own = proc () = own.playToday(second))

proc orderTables*(contest: Contest) =
  let (own, second, computer) = (contest.own, contest.second, contest.offices.hosted)
  contest.doBoth("tables on " & $contest.offices.world.game.today.get,
                 hosted = proc () = discard computer.call(orderTablesAt, noRegisters),
                 own = proc () = own.orderTables(second))

proc playRest*(contest: Contest) =
  ## What a day has after the competitions.
  contest.playMatches
  contest.orderTables

proc finishDay*(contest: Contest) =
  ## The rest of a day on which the competitions have gone on already, and the next morning.
  contest.playRest
  contest.goTo(contest.offices.world.game.today.get.dayAfter)

proc playDays*(contest: Contest; count: int; compareEach = 0) =
  ## Let days go by, from today on: what the competitions do, the matches, and the tables.
  for number in 1 .. count:
    contest.letCompetitionsGoOn
    contest.playRest
    let today = contest.offices.world.game.today.get
    if compareEach > 0 and number mod compareEach == 0: contest.compare("after " & $today)
    contest.goTo(today.dayAfter)

proc close*(contest: Contest) = contest.offices.close
