## The calendar in the port's world against the one in the original's memory: the same matches, the
## same luck and the same pages. The port arranges the matches in both: only where they are kept is
## compared. `tarranging`, `tcalendar`, `tdayfixtures` and `tteamfixtures` compare the rules and
## pages with the original's.

import std/[options, os, random, sequtils, sets]
import host/[computer, original_fixture_office, page_display]
import mode/[arranging, day_fixtures, day_results, fixture_office, team_fixtures]
import offices/[doors, own_competition_office, own_fixture_office, own_prizes]
import original_saves/[guest_memory, live_game, live_random]
import sim/[competition_ranks, grounds, teams]
import ui/display
import offices as office_pairs
import fixture_walks, pairs, states, suites
import world/worlds except Player
from player import controlNumbers, doneControl

const
  crowdSize = 12
  silentWishes = 120
  shownWishes = 25
  youngMatches = 5
  lastMonth = 6 ## see `tarranging.nim`
  (seasonButton, homeButton, cancelButton, nextPage) = (5, 1, 3, 7)
  (opponentName, matchReport, offeredMatch, daysOnPage) = (10, 30, 50, 15)
  (viewTable, toBeShown, reportOfDay) = (2, 30, 50)
  yes = 1

type Pick = tuple[hosted, own: FixtureOffice, first, second: Display]

proc newPick(offices: Offices): Pick =
  ## Both offices. What the second leads to is shown by the computer that it has for its pages.
  let (world, screen) = (offices.world, offices.screen)
  let doors = newDoors()
  let elsewhere = screen.newFixtureOffice
  doors.openReport = proc (report: MatchReport) =
    elsewhere.showReport(world.reports.find(report) + 1)
  doors.openTable = proc (competition: CompetitionId; team: Option[ClubId]) =
    elsewhere.showTable(competition)
  let display = screen.newHostDisplay
  doors.connectPrizes(display, world.newCompetitionOffice(display, doors))
  (offices.hosted.newFixtureOffice, world.newFixtureOffice(display, doors),
   offices.hosted.newHostDisplay, display)

proc doBoth(offices: Offices; pick: Pick; where: string;
            work: proc (office: FixtureOffice; display: Display) {.gcsafe.}): Answer
            {.discardable.} =
  ## Let both offices do the same.
  offices.doBoth(where, own = proc () = work(pick.own, pick.second), hosted = proc () =
    pick.hosted.lookAgain
    work(pick.hosted, pick.first))

proc pickTeams(random: var Rand; game: Game; count: int; isNational: bool): seq[ClubId] =
  result = @[]
  while result.len < count:
    let id = ClubId(random.rand(game.clubs.len - 1))
    if game.isReal(id) and game.isNational(id) == isNational and id notin result: result.add id

func drawsGround(game: Game; proposal: Proposal): bool =
  ## Does the match need some luck?
  game.round(proposal.competition, proposal.round).groundRule notin {onOwnGround, onFixedGround} or
    game.movesFromHome(proposal)

proc drawWish(random: var Rand; game: Game; teams: array[bool, seq[ClubId]]): Arrangement =
  ## Any two teams, in any round that is still to come.
  while true:
    let id = CompetitionId(random.rand(game.competitions.len - 1))
    template competition: untyped = game.competitions[id]
    let usable = toSeq(0 .. competition.rounds.high).filterIt(
      competition.rounds[it].date.isSome and competition.rounds[it].leg != secondLeg and
      game.today.get < competition.rounds[it].date.get and
      competition.rounds[it].date.get.month != lastMonth)
    if usable.len == 0: continue
    let number = random.sample(usable)
    let some = teams[competition.kind == international]
    result.proposal = Proposal(competition: id, round: number,
                               teams: [random.sample(some), random.sample(some)])
    if result.proposal.teams[homeSide] == result.proposal.teams[awaySide]: continue
    result.start = competition.rounds[number].date.get
    result.direction = if random.rand(1) == 0 and competition.kind == league: backward else: forward
    if result.direction == backward: result.limit = game.today
    return

proc arrangeMany(offices: Offices; pick: Pick) =
  ## So many matches of a few teams that they get into each other's way. Nobody is told of them, so
  ## that all luck is that of the rules.
  let game = offices.world.game
  var random = initRand(2)
  let teams: array[bool, seq[ClubId]] = [random.pickTeams(game, crowdSize, false),
                                         random.pickTeams(game, crowdSize, true)]
  for number in 1 .. silentWishes:
    var wish = random.drawWish(game, teams)
    while game.isGreatEvening(wish.proposal.competition, wish.proposal.round):
      wish = random.drawWish(game, teams)
    if number mod 10 == 0: wish.ground = some(teams[number mod 20 == 0][0])
    let asked = wish
    if offices.doBoth(pick, $asked.proposal, proc (office: FixtureOffice; display: Display) =
      office.arrange(display, asked)).isNone:
        raise newException(Mismatch, "somebody was told of " & $asked.proposal)

proc arrangeForTheYoung(offices: Offices; pick: Pick) =
  ## Matches of under-21 teams, which are at the grounds of clubs in the country of the first.
  let game = offices.world.game
  let teams = toSeq(game.clubs.ids).filterIt(game.clubs[it].isUnder21 and game.isReal(it))
  for number in 0 ..< youngMatches:
    let proposal = Proposal(competition: game.famous[under21Matches],
                            teams: [teams[number], teams[^(number + 1)]])
    let date = game.today.get.daysLater(10 + 7 * number)
    offices.doBoth(pick, $proposal, proc (office: FixtureOffice; display: Display) =
      office.arrange(display, Arrangement(proposal: proposal, start: date, direction: forward)))

proc tell(offices: Offices; pick: Pick; wish: Arrangement) =
  ## Arrange a match, and read all that people are told of it.
  var answer = offices.doBoth(pick, $wish.proposal,
    proc (office: FixtureOffice; display: Display) = office.arrange(display, wish))
  var hasSeenDraw = false
  while answer.isNone:
    if not hasSeenDraw and 2 in offices.pages.port.controlNumbers:
      hasSeenDraw = true
      offices.pages.press(2, "the draw")
    answer = offices.pages.press(doneControl, $wish.proposal & ", told")

proc arrangeAndTell(offices: Offices; pick: Pick) =
  ## Matches of teams that people lead, who are told of each. None of these needs luck, as the
  ## photos behind the messages take the same.
  let game = offices.world.game
  var random = initRand(1)
  var teams: array[bool, seq[ClubId]] = [random.pickTeams(game, 2, false),
                                         random.pickTeams(game, 2, true)]
  for team in game.clubs.ids:
    if game.isLedByHuman(team): teams[game.isNational(team)].add team
  for number in 1 .. shownWishes:
    var wish = random.drawWish(game, teams)
    while game.drawsGround(wish.proposal): wish = random.drawWish(game, teams)
    if number mod 2 == 0: wish.reason = "It is raining."
    offices.tell(pick, wish)

proc rewardPeople(offices: Offices; pick: Pick): int =
  ## Let a team that a person leads come to each round of a cup that is paid for. Returns how many.
  let game = offices.world.game
  let team = toSeq(game.clubs.ids).filterIt(game.isLedByHuman(it) and not game.isNational(it))[0]
  var random = initRand(3)
  let rival = random.pickTeams(game, 1, false)[0]
  result = 0
  for id, competition in game.competitions:
    if competition.kind in {league, international} or competition.prize == 0: continue
    for number, round in competition.rounds:
      let proposal = Proposal(competition: id, round: number, teams: [team, rival])
      if round.date.isNone or round.leg == secondLeg or round.baseStage <= firstRound or
        round.date.get <= game.today.get or round.date.get.month == lastMonth or
        game.drawsGround(proposal): continue
      offices.tell(pick, Arrangement(proposal: proposal, start: round.date.get, direction: forward))
      inc result

proc findOtherPlace(offices: Offices; pick: Pick): string =
  ## Where the offices do not agree about how a team stands.
  let world = offices.world
  for id, campaign in world.campaigns:
    for team in campaign.entrants & @[ClubId(592)]:
      let where = $id & ", " & $team
      if pick.hosted.findPlace(team, id) != pick.own.findPlace(team, id): return "place " & where
      let isOver = world.clubAnnals[team].season.cups.anyIt( # nobody asks then
        it.competition == id and it.ending in {winners, runnersUp})
      if not isOver and pick.hosted.readProgress(team, id) != pick.own.readProgress(team, id):
        return "progress " & where
      let answers = new array[2, bool]
      let (competition, hosted, own) = (id, pick.hosted, pick.own)
      let club = team
      offices.doBoth(where, hosted = proc () = answers[0] = hosted.isInRound(club, competition),
                     own = proc () = answers[1] = own.isInRound(club, competition))
      if answers[0] != answers[1]: return "round " & where
  ""

proc finish(offices: Offices; answer: Answer; where: string): int =
  ## Leave all pages, and return how many there were.
  var answer = answer
  result = 0
  while answer.isNone:
    inc result
    answer = offices.pages.press(doneControl, where & ", page " & $result)

proc setDay(offices: Offices; day, month: int) =
  for computer in [offices.hosted, offices.screen]: computer.memory.goTo(day, month)
  offices.world.game.today = offices.hosted.memory.readGame.today

proc pressFirst(offices: Offices; first, count: int; where: string): bool =
  ## Press the first control of a kind, if there is one.
  for number in offices.pages.port.controlNumbers:
    if number in first ..< first + count:
      offices.pages.press(number, where & ", " & $number)
      return true
  false

proc callOff(offices: Offices; where: string): bool =
  ## Call off the first friendly match on the next pages of the calendar of a team.
  for page in 1 .. 4:
    offices.pages.press(nextPage, where)
    for number in offices.pages.port.controlNumbers:
      if number notin opponentName ..< opponentName + daysOnPage: continue
      offices.pages.press(cancelButton, where & ", cancel")
      offices.pages.press(number, where & ", cancel " & $number)
      if yes in offices.pages.port.controlNumbers:
        offices.pages.press(yes, where & ", sure")
        return true
      offices.pages.press(doneControl, where & ", not that one")
  false

suite "the fixture office of a world":
  test "finds the same days and grounds with the same luck":
    for month in ["1997-08", "1998-02"]:
      let offices = newOffices(seasonFolder / month)
      let pick = offices.newPick
      offices.arrangeMany(pick)
      offices.arrangeForTheYoung(pick)
      check offices.world.random == offices.hosted.memory.readRandom
      check offices.world.random != offices.luck
      check offices.findDifference(offices.world.random) == ""
      check offices.findOtherPlace(pick) == ""
      offices.close
  test "keeps matches of young countries friendly when they move to a ground":
    # In a new game they have no rounds at first.
    var matches = Competition()
    matches.moveToCountry(1)
    check matches.rounds == @[CompetitionRound(stage: friendlyMatch),
                              CompetitionRound(stage: friendlyMatch, groundRule: inHostCountry)]
  test "tells people of their matches, and pays them":
    let offices = newOffices(severalManagers.makePath)
    let pick = offices.newPick
    offices.arrangeAndTell(pick)
    check offices.findDifference == ""
    offices.close
  test "pays people for each round of a cup that they come to":
    let offices = newOffices(severalManagers.makePath)
    let pick = offices.newPick
    check offices.rewardPeople(pick) > 5
    check offices.findDifference == ""
    offices.close
  test "shows days, tables and reports":
    let offices = newOffices(seasonFolder / "1998-02", proc (memory: GuestMemory) =
      memory.employ("Arsenal", "Man Utd"))
    let pick = offices.newPick
    let premier = offices.world.game.famous[englishPremier]
    let wish = DayWish(date: Date(year: 1998, month: 1, day: 31), competition: some(premier))
    offices.doBoth(pick, "a day", proc (office: FixtureOffice; display: Display) =
      var seen: HashSet[ClubId]
      office.showDay(display, wish, seen))
    check offices.pressFirst(reportOfDay, 20, "a report")
    offices.pages.press(doneControl, "after the report")
    check offices.pressFirst(viewTable, 1, "the table")
    offices.pages.press(doneControl, "after the table")
    check offices.finish(none(int32), "the day") == 1
    var pages = 0
    for (day, month) in [(27, 9), (3, 1), (5, 4), (20, 7)]:
      offices.setDay(day, month)
      pages += offices.finish(offices.doBoth(pick, "results",
        proc (office: FixtureOffice; display: Display) = office.showResults(display)), "results")
      pages += offices.finish(offices.doBoth(pick, "next matches",
        proc (office: FixtureOffice; display: Display) = office.tellNextMatches(display)), "next")
    offices.doBoth(pick, "days to come", proc (office: FixtureOffice; display: Display) =
      var seen: HashSet[ClubId]
      office.showDay(display, DayWish(date: Date(year: 1998, month: 4, day: 18)), seen))
    check offices.pressFirst(toBeShown, 20, "a wanted match")
    check offices.finish(none(int32), "days to come") == 1
    check pages > 2
    check offices.findDifference == ""
    offices.close
  test "arranges friendly matches and calls them off":
    let offices = newOffices(severalManagers.makePath)
    let pick = offices.newPick
    let team = offices.world.game.findTeam(arsenal)
    let where = "friendlies"
    offices.doBoth(pick, where, proc (office: FixtureOffice; display: Display) =
      office.showTeamFixtures(display, team))
    offices.pages.press(seasonButton, where)
    for opponent in [8, 21, 30]:
      for number in [homeButton, opponent, nextPage]: offices.pages.press(number, where)
      if offices.pressFirst(offeredMatch, daysOnPage, where):
        while seasonButton notin offices.pages.port.controlNumbers: offices.pages.press(yes, where)
    check offices.callOff(where)
    check offices.finish(none(int32), where) == 1
    check offices.world.game.clubs[team].cancelledFriendlies == 1
    check offices.findDifference == ""
    offices.close
