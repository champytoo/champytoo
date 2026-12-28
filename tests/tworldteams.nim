## The pages of teams of a world, and all that they lead to, against the original's.

import std/[options, os, sequtils]
import known_runs, pairs, player, states, suites, visits, walks, world_days
import host/computer
import original_saves/[addresses, original_memory]
import sim/teams
import sim/teams/squads
import sim/games except Player
import ui/squad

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
  for number in toSeq(ord(generalButton) .. ord(tablesButton)) & nameTarget:
    if not pages.original.has(number): continue
    pages.press(number, where & ", button " & $number)
    pages.goBackTo(where & ", button " & $number, proc (): bool = pages.original.showsTeam(open))

proc lookAt(visit: TeamVisit; team: ClubId) =
  ## Everything on one page.
  let where = "team " & $team
  visit.openSquad(team, where, proc (pages: Pair) =
    pages.turnTopics(where)
    if pages.original.isDraggable(shirtTarget): pages.moveShirts(where)
    pages.followButtons(where)
    pages.press(doneControl, where & ", done"))

proc listLoanTeams(game: Game): seq[ClubId] =
  ## The two teams of a few players who are on loan.
  result = @[]
  for id, player in game.players:
    if player.club.isNone or player.loanClub.isNone or not player.isOnLoan: continue
    if game.clubs[player.club.get].hasPlayer(id) and result.len < 2 * mostLoans:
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
      for control in [nameTarget, doneControl, ord(topicButton), doneControl]:
        let number = control
        pages.act("holding the button on " & $number, proc (player: Player) = player.hold(number)))
    visit.close
