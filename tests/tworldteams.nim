## The pages of teams of a world, with tactics and national squads, against the original's.

import std/[options, os, sequtils]
import helpers/[displays, known_runs, pairs, player, prepared_teams, states, suites, visits, walks,
                world_days]
import host/[addresses, computer, devices, live_game, processor, slots]
import original_saves/original_memory
import play/countries/associations
import sim/[clubs, lists, teams]
import sim/countries/national_squads
import sim/matches/matches
import sim/teams/[formations, squads]
import ui/[lettering, squad, tactics]
import world/bookkeeping
import play/matches/tactics as tacticsPage
import play/days/everybody except Player
import sim/games except Player
from sim/teams/lineups import takeFormation

# --- The pages of teams ---
# The pages of teams of a world, and all that they lead to, against the original's.

const
  openSquadsAt = 0xA44964'u32.listed
  england = ClubId(755)
  firstTeam = 5 ## those before are no real teams
  topicCount = ord(high(SquadTopic)) + 1
  mostLoans = 4 ## to look at both teams of
  emptyPlace = (x: 320, y: 88) ## a place without a control
  seasonState = seasonFolder / "1998-02" ## when some contracts are about to end

  # What to drag where; -1 is where no control is.
  nowhere = -1
  shirtMoves = [(64, 0), (65, 3), (66, 5), (3, 5), (64, 7), (74, 33), (0, 12), (75, 14), (65, 14),
                (14, 65), (12, 3), (79, 20), (14, 20), (20, nowhere), (66, nowhere), (66, 66),
                (9, 1), (5, 5), (68, 40)]

proc nameDuties(club: var Club) =
  ## Let the team have a captain, and others for their duties.
  (club.captain, club.penalties, club.corners, club.freeKicks) = (2, 3, 2, 8)

proc pressTopic(pages: Pair; isBackward: bool; where: string) =
  pages.act(where, proc (player: Player) =
    if isBackward: player.pressLeftHalf(ord(topicButton)) else: player.press(ord(topicButton)))

proc turnTopics(pages: Pair; where: string) =
  ## Go through all that the list can tell, there and back.
  for isBackward in [false, true]:
    for i in 1 .. topicCount:
      pages.pressTopic(isBackward, where & ", topic " & $i & (if isBackward: " back" else: ""))

proc moveShirts(pages: Pair; where: string) =
  ## Give shirts to players, exchange them, and take them away.
  for move in shirtMoves:
    let (number, target) = move
    pages.act(where & ", shirt " & $number & " to " & $target, proc (player: Player) =
      if target == nowhere: player.dragTo(number, emptyPlace.x, emptyPlace.y)
      else: player.drag(number, target))
  pages.pressTopic(isBackward = false, where & ", a topic after the shirts")

func countOpen(player: Player): uint8 = player.computer.memory.read(openSquadsAt, uint8)

proc showsTeam(player: Player; open: uint8): bool =
  ## Does it show the page of a team, with so many of them open?
  player.countOpen == open and player.has(ord(topicButton))

proc followButtons(pages: Pair; where: string) =
  ## Open each page that a button leads to, and come back.
  let open = pages.original.countOpen
  for number in toSeq(ord(generalButton) .. ord(tablesButton)) & squad.nameTarget:
    if not pages.original.has(number): continue
    pages.press(number, where & ", button " & $number)
    pages.goBackTo(where & ", button " & $number, proc (): bool = pages.original.showsTeam(open))

proc lookAt(visit: TeamVisit; team: ClubId) =
  ## Everything on one page.
  let where = "team " & $team
  visit.openSquad(team, where, proc (pages: Pair) =
    pages.turnTopics(where)
    if pages.original.isDraggable(squad.shirtTarget): pages.moveShirts(where)
    pages.followButtons(where)
    pages.press(doneControl, where & ", done"))

proc listLoanTeams(game: Game): seq[ClubId] =
  ## The two teams of a few players who are on loan.
  result = @[]
  for id, player in game.players:
    if player.club.isNone or player.loanClub.isNone or not player.isOnLoan: continue
    if game.clubs[player.club.get].isInSquad(id) and result.len < 2 * mostLoans:
      result.add [player.club.get, player.loanClub.get]

proc listTeams(game: Game; step: int): seq[ClubId] =
  ## Every so many teams from everywhere, some with reserves, some that lend or borrow players, and
  ## one that exists no more.
  let teams = toSeq(game.clubs.ids)[firstTeam .. ^1]
  let withReserves = teams.filterIt(game.clubs[it].reserves.isSome)
  for i in countup(0, teams.high, step): result.add teams[i]
  for i in countup(0, withReserves.high, step div 50 + 1): result.add withReserves[i]
  result.add game.listLoanTeams
  result.add teams.filterIt(game.clubs[it].continent == some(defunct))[0]

proc glanceAtTeams(path: string; step: int) =
  ## Look at teams from everywhere, at each about something else.
  let visit = newTeamVisit(path)
  for i, team in visit.game.listTeams(step):
    let where = "team " & $team
    visit.openSquad(team, where, proc (pages: Pair) =
      if pages.original.has(ord(topicButton)): # or it is a message
        let steps = i mod topicCount
        let isBackward = steps > topicCount div 2
        for _ in 1 .. (if isBackward: topicCount - steps else: steps):
          pages.pressTopic(isBackward, where)
      pages.press(doneControl, where & ", done"))
  visit.compareGames("the teams")
  visit.close

proc applyForJob(state: State) =
  ## Ask the first team without a manager for his job.
  let visit = newTeamVisit(state)
  template game: untyped = visit.days.world.game
  let vacant = toSeq(game.clubs.ids).filterIt(game.isPlayed(it) and
    game.clubs[it].manager.isNone and not game.clubs[it].isReserveTeam)
  visit.openSquad(vacant[0], "a job", proc (pages: Pair) =
    let open = pages.original.countOpen
    pages.press(ord(applyButton), "a job, applying")
    for step in 1 .. 9:
      if pages.original.showsTeam(open): break
      pages.press(pages.original.controlNumbers[0], "a job, step " & $step)
    pages.press(doneControl, "a job, done"))
  visit.compareGames("a job")
  visit.close

proc pressWithoutYoungTeam() =
  ## Press the button for the younger team on the page of a country that has none.
  let visit = newTeamVisit(mainMenu)
  template game: untyped = visit.days.world.game
  let countries = toSeq(game.clubs.ids).filterIt(game.isNational(it) and
    not game.clubs[it].isUnder21 and game.findUnder21(it).isNone)
  visit.openSquad(countries[0], "no younger team", proc (pages: Pair) =
    let open = pages.port.countOpen
    pages.press(ord(relatedButton), "no younger team, the button")
    check pages.port.showsTeam(open)
    pages.press(doneControl, "no younger team, done"))
  visit.close

suite "the page of a team in a world":
  for state in [mainMenu, matchDay]:
    comparedTest "is the original's, and leads to the same, " & $state:
      let visit = newTeamVisit(state)
      visit.change(arsenal, nameDuties)
      for team in [arsenal, england]: visit.lookAt(team)
      visit.compareGames("both teams")
      visit.close

  comparedTest "leads to a job as the original's does":
    applyForJob(mainMenu)

  comparedTest "has no job for anybody if nobody plays":
    applyForJob(unattended)

  comparedTest "leads nowhere from a country without a younger team":
    pressWithoutYoungTeam()

  comparedTest "is the original's for teams from everywhere":
    glanceAtTeams(mainMenu.makePath, 211)

  comparedTest "is the original's in the middle of a season":
    if fileExists(seasonState): glanceAtTeams(seasonState, 211) else: skip()

  comparedTest "is not clicked by a button that was held while it opened":
    let visit = newTeamVisit(mainMenu)
    visit.openSquad(arsenal, "holding the button", proc (pages: Pair) =
      for control in [squad.nameTarget, doneControl, ord(topicButton), doneControl]:
        let number = control
        pages.act("holding the button on " & $number, proc (player: Player) = player.hold(number)))
    visit.close

# --- National squads ---
# The national squads of a world, against those of the original: whom the computer calls up, what
# people are told about their own squads, and the page on which they call somebody up.

const
  onlyChecks = 1
  buttonsOfPage = 3
  beforeSeason = Date(year: 1997, month: 7, day: 16)
  beforeQualifiers = Date(year: 1997, month: 8, day: 10)
  dayAfterNaming = Date(year: 1997, month: 8, day: 12)
  playersToCallUp = 6

type Occasion = tuple[date: Date; squadSize, missing: int]

const occasions: seq[Occasion] = @[
  (beforeSeason, 0, 0), (beforeQualifiers, 0, 0), (beforeQualifiers, 9, 2),
  (beforeQualifiers, 18, 0), (beforeQualifiers, 25, 0), (beforeQualifiers, 26, 0),
  (dayAfterNaming, 27, 1), (dayAfterNaming, 22, 4), (dayAfterNaming, 20, 0)]

proc shareSquads(days: WorldDays) =
  ## Let the hosted game have the national teams of the world, and what players are called up for.
  let memory = days.hosted.memory
  for id in days.world.game.clubs.ids:
    if days.world.game.isNational(id): memory.writeClub(id, days.world.game.clubs[id])
  for id, player in days.world.game.players:
    if memory.readPlayer(id).callUp != player.callUp or player.daysInjured > 0:
      memory.writePlayer(id, player)

proc visit(days: WorldDays; people: People; where: string) =
  ## See if somebody forgot a squad, and then let all countries name theirs.
  var hosted, own: bool
  days.compareStep(where & ", checks",
    hosted = proc () =
      hosted = (days.hosted.call(nameSquadsAt, {eax: onlyChecks}) and 0xFF) != 0,
    own = proc () = own = people.haveAllNamedSquads)
  note($own)
  check isAlone() or hosted == own
  days.compareStep(where & ", squads", nameSquadsAt, proc () = people.letCountriesNameSquads)

proc compareSquads(path: string; starts: openArray[Date]; areManyInjured = false) =
  ## Let some days from each date on bring nothing but national squads, from which some withdraw.
  const daysToSee = 3
  let days = newWorldDays(path)
  let people = newPeople(days.world, days.display, pageBugs)
  if areManyInjured:
    days.world.game.injureMany
    days.shareSquads
  for start in starts:
    var date = start
    for _ in 1 .. daysToSee:
      days.goTo(date)
      days.visit(people, $date)
      days.world.game.withdrawSome
      days.shareSquads
      date = date.dayAfter
  days.close

proc choose(pages: Pair; action: int; where: string) =
  ## Do something on the page of a player, if it is offered. The last button answers every question
  ## with yes.
  if action notin pages.port.controlNumbers: return
  pages.press(action, where)
  while pages.port.controlNumbers.len < buttonsOfPage:
    pages.press(pages.port.controlNumbers[^1], where)

proc callUp(days: WorldDays; people: People; player: PlayerId; where: string) =
  ## Click all that the page of a player offers.
  proc clickAll(pages: Pair) =
    for action in [0, 1, 0, 2, 3, 2]: pages.choose(action, where & ", " & $action)
    check pages.press(doneControl, where).isSome
  days.walkStep(where, proc () = discard days.hosted.call(callUpPageAt, {eax: int(player)}),
                proc () = people.letPersonCallUp(player), clickAll)

proc compareOwnSquads() =
  ## Let a person lead England, with squads of all sizes, and call up some players on each day.
  let days = newWorldDays(mainMenu.makePath, leadCountry)
  let people = newPeople(days.world, days.display, pageBugs)
  let members = days.world.game.listGoodOnes
  for number, occasion in occasions:
    days.goTo(occasion.date)
    days.world.game.nameSquad(occasion.squadSize, occasion.missing)
    days.shareSquads
    days.visit(people, $occasion)
    days.world.game.nameSquad(occasion.squadSize, occasion.missing)
    days.shareSquads
    for turn in 0 ..< playersToCallUp:
      let player = members[(number * playersToCallUp + turn * 5) mod members.len]
      days.callUp(people, player, $occasion & ", player " & $int(player))
    days.compareWorlds($occasion & ", the page")
  days.close

proc countBusy(kept: set[Bug]): int =
  ## Let all countries name squads. How many players under 21 have a match of their club soon after
  ## that of their country?
  let world = restoreFrom(seasonFolder / "1997-08").computer.readWorld
  template game: untyped = world.game
  (game.today, game.weekday) = (some(beforeQualifiers), beforeQualifiers.weekday)
  newPeople(world, newQuietDisplay(readGameFonts().measure), kept)
    .letCountriesNameSquads
  result = 0
  for team, squad in game.clubs:
    if not squad.isUnder21: continue
    let match = game.findUnder21Match(team, world.fixturesOn)
    for id in squad.squadPlayers:
      template player: untyped = world.game.players[id]
      if player.callUp == inUnder21Team and player.club.isSome and
          game.findClubMatch(player.club.get, match.date, world.fixturesOn).isSoon: inc result

suite "the national squads of a world":
  comparedTest "are those of the original when nobody plays":
    compareSquads(seasonFolder / "1997-10", [Date(year: 1997, month: 10, day: 1),
                                            Date(year: 1997, month: 11, day: 5)])
  comparedTest "are those of the original for the matches of a tournament":
    compareSquads(seasonFolder / "1998-05", [Date(year: 1998, month: 5, day: 31)],
                  areManyInjured = true)
  comparedTest "are those of the original when a person leads a club":
    compareSquads(mainMenu.makePath, [beforeQualifiers])
  comparedTest "are those that a person who leads a country names":
    compareOwnSquads()
  test "leave the young players to clubs that need them":
    check countBusy({}) == 0
    check countBusy({wrongDayForUnder21}) > 0

# --- Tactics ---
# The pages of tactics of a world against the original's, before a match and during it.

const
  showTacticsAt = 0x6CBDC'u32
  teamStep = 97
  noControl = 0
  yesControl = 1
  freeShirt = 15 ## that nobody wears

  # What to drag where, and with which button.
  places = [(2, 20, leftButton), (0, 13, leftButton), (3, 30, leftButton), (9, 0, leftButton),
            (4, 18, rightButton), (5, 7, rightButton), (6, 0, rightButton), (7, 28, leftButton),
            (8, 8, leftButton), (10, 9, leftButton), (1, 21, rightButton), (1, 26, leftButton),
            (1, 1, leftButton), (3, 21, rightButton)]
  placesInMatch = [(2, 13, leftButton), (6, 30, rightButton)]
  exchanges = [(1, 2), (12, 13), (3, 12), (13, 4), (5, doneControl), (3, 14), (15, 6), (14, 7)]
  exchangesOfKeepers = [(12, 0), (3, 11)] ## so that somebody else gets his place

  captains = dutyTargets[captaincy]
  penaltyTakers = dutyTargets[penalties]
  cornerTakers = dutyTargets[corners]
  freeKickTakers = dutyTargets[freeKicks]
  marks = [(captains, captains + 4), (captains + 4, tactics.nameTarget + 6),
           (captains + 6, tactics.nameTarget + 13), (captains + 6, doneControl),
           (penaltyTakers + 8, penaltyTakers + 1), (penaltyTakers + 1, tactics.nameTarget + 2),
           (cornerTakers + 10, tactics.nameTarget + 8), (cornerTakers + 8, cornerTakers + 9),
           (freeKickTakers + 7, tactics.nameTarget + 10)]
  shootoutMarks = [(penaltyTakers + 8, penaltyTakers + 2),
                   (penaltyTakers + 2, tactics.nameTarget + 9),
                   (penaltyTakers + 3, penaltyTakers + 10)]

proc dress(club: var Club) =
  ## Give the first players of the squad the shirts, but one to nobody, and name the captain.
  for number, shirt in club.shirts.mpairs:
    shirt.wearer = if number == freeShirt: none(PlayerId) else: club.squad[number - 1]
  club.captain = 1
  club.isCaptainChosen = false

proc open(visit: TeamVisit; request: TacticsRequest; where: string; walk: proc (pages: Pair)) =
  let teamPages = visit.parts.teamPages
  visit.days.walkStep(where, proc () =
    discard visit.days.hosted.call(showTacticsAt, {
      eax: int(request.team), edx: ord(request.side), ebx: ord(request.isShootout)}),
    proc () = teamPages.showTactics(request), walk)

proc pressButtons(pages: Pair; where: string) =
  ## Every formation and style, there and back.
  for (target, count) in [(formationTarget, allFormations.len), (styleTarget, styles.len)]:
    let (number, button) = (target, where & ", button " & $target)
    for i in 0 .. count: pages.press(number, button & ", " & $i)
    for i in 0 .. count:
      pages.act(button & " back, " & $i, proc (player: Player) = player.pressLeftHalf(number))

proc drag(pages: Pair; number, target: int; where: string; button = leftButton) =
  ## Drag a control onto another, and leave the message that this may lead to.
  let place = where & ", from " & $number & " to " & $target
  pages.act(place, proc (player: Player) = player.drag(number, target, button))
  if not pages.original.has(formationTarget): pages.press(doneControl, place & ", message")

proc dragAll(pages: Pair; list: openArray[(int, int)]; where: string) =
  for (number, target) in list: pages.drag(number, target, where)

proc movePlayers(pages: Pair; list: openArray[(int, int, MouseButton)]; where: string) =
  for (player, place, button) in list:
    pages.drag(playerTarget + player, placeTarget + place, where, button)

proc usePage(state: State) =
  ## Everything on the page before a match.
  let (visit, where) = (newTeamVisit(state), $state)
  visit.change(arsenal, dress)
  visit.open(TacticsRequest(team: arsenal), where, proc (pages: Pair) =
    pages.dragAll(marks, where)
    pages.movePlayers(places, where)
    pages.drag(playerTarget + 2, doneControl, where)
    for number in [undoTarget, rulesTarget, doneControl, tactics.nameTarget, doneControl]:
      pages.press(number, where & ", button " & $number)
    pages.pressButtons(where)
    pages.drag(marks[0][0], marks[0][1], where)
    pages.press(doneControl, where & ", done"))
  visit.compareGames(where)
  visit.close

proc nameTakers() =
  ## Before a shootout five players are named.
  let visit = newTeamVisit(matchDay)
  visit.change(arsenal, dress)
  visit.open(TacticsRequest(team: arsenal, isShootout: true), "a shootout", proc (pages: Pair) =
    pages.dragAll(shootoutMarks, "a shootout")
    pages.press(doneControl, "a shootout, done"))
  visit.compareGames("a shootout")
  visit.close

proc changeTeam(pages: Pair; where: string; answer: int) =
  ## Bring players on, and answer the question at the end.
  pages.dragAll(exchanges, where)
  for number in [formationTarget, undoTarget]: pages.press(number, where & ", button " & $number)
  pages.dragAll(exchangesOfKeepers, where)
  pages.press(formationTarget, where & ", another formation")
  pages.movePlayers(placesInMatch, where)
  pages.press(doneControl, where & ", done")
  pages.press(answer, where & ", answer")

proc playOn(answer: int) =
  ## Change a team during a match, on its page alone.
  let visit = newTeamVisit(inMatch)
  template match: untyped = visit.days.world.current.match
  let (ours, theirs) = (match.findSide(arsenal).get, match.findSide(arsenal).get.other)
  visit.open(TacticsRequest(team: match.teams[theirs].club.get, side: theirs), "the opponent",
             proc (pages: Pair) = pages.press(doneControl, "the opponent, done"))
  visit.open(TacticsRequest(team: arsenal, side: ours), "in a match",
             proc (pages: Pair) = pages.changeTeam("in a match", answer))
  visit.compareGames("in a match")
  visit.close

proc loseSomebody() =
  ## Without No. 8 a team that attacks in 5-3-2 stands like one that does not. The page still knows
  ## which it was if he goes while it is open, as he does when he is lent from his own page.
  const (attacking, tellsApart) = (14, 8)
  let visit = newTeamVisit(mainMenu)
  visit.change(arsenal, proc (club: var Club) =
    club.dress
    club.takeFormation(attacking))
  visit.open(TacticsRequest(team: arsenal), "a gap", proc (pages: Pair) =
    pages.press(tactics.nameTarget, "a gap, the page of a player")
    visit.change(arsenal, proc (club: var Club) = club.shirts[tellsApart].wearer = none(PlayerId))
    pages.press(doneControl, "a gap, back")
    pages.press(doneControl, "a gap, done"))
  visit.compareGames("a gap")
  visit.close

proc glanceAtTeams(path: string) =
  ## Every so many teams from everywhere: some with shirts, some of these with made-up players.
  let visit = newTeamVisit(path)
  for number in countup(firstTeam, visit.game.clubs.len - 1, teamStep):
    let (team, where) = (ClubId(number), "team " & $number)
    if number mod 3 == 0: visit.fillUp(team)
    if number mod 2 == 0: visit.change(team, dress)
    visit.open(TacticsRequest(team: team), where,
               proc (pages: Pair) = pages.press(doneControl, where & ", done"))
  visit.compareGames("the teams")
  visit.close

suite "the page of tactics in a world":
  for state in [mainMenu, matchDay]:
    comparedTest "is the original's before a match, " & $state:
      usePage(state)

  comparedTest "keeps the formation when a player goes meanwhile":
    loseSomebody()

  comparedTest "is the original's before a shootout":
    nameTakers()

  for answer in [noControl, yesControl]:
    comparedTest "is the original's during a match, " & $answer:
      playOn(answer)

  comparedTest "is the original's for teams from everywhere":
    glanceAtTeams(mainMenu.makePath)

  comparedTest "is the original's in the middle of a season":
    if fileExists(seasonState): glanceAtTeams(seasonState) else: skip()
