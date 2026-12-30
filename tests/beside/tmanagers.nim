## What people who play do about their jobs, and the tables of managers, in a world and in the
## original.

import std/[options, os, sequtils]
import helpers/[busy_clubs, known_runs, menu_days, pairs, player, prepared_teams, states, suites,
                visits, walks, world_days]
import host/[addresses, live_game, processor, slots]
import original_saves/[game_reader, original_memory]
import play/managers/[manager_pages, new_managers]
import play/teams/opened_pages
import sim/[clubs, teams]
import sim/teams/[squads, team_search]
import ui/[menus, player, squad, team_choice]
import sim/games except Player
import sim/managers/manager_years as joining
import world/worlds except Player

# --- Decisions ---
# What people who play do about their jobs, in a world and in the original: they join, go on
# holiday, resign and retire.

const
  (yes, no) = (1, 0)
  lastNameAt = 4'u32 ## in the record of a manager
  hugeCrowd = 99_999

type Teams = tuple[ordinary, withPlayer, national: ClubId]
  ## Some that differ in who leads them: somebody, one who still plays, and one who leads a country.

func findTeams(game: Game): Teams =
  result = (ordinary: ClubId(0), withPlayer: ClubId(0), national: ClubId(0))
  for id, club in game.clubs:
    if club.manager.isNone or not game.isPlayed(id): continue
    let manager = game.managers[club.manager.get]
    if manager.human.isSome: continue
    if game.isNational(id):
      if not club.isUnder21: result.national = id
    elif club.division.isNone: continue
    elif manager.player.isSome: result.withPlayer = id
    else: result.ordinary = id

proc takeNames(memory: OriginalMemory) =
  ## Let whoever plays have given no name.
  for human in memory.readGame.humans.items:
    let record = human.manager.placeOf.address
    for place in [record, record + lastNameAt]:
      let text = memory.read(place, Address)
      memory.write(place, text + Address(memory.readText(text).len)) # where it ends

proc prepareForPeople(memory: OriginalMemory) =
  ## Let two teams have had a crowd this season that nobody has noted as their biggest yet, and let
  ## somebody have said something about their jobs.
  memory.passSeasons
  let teams = memory.readGame.findTeams
  for team in [teams.ordinary, teams.withPlayer]:
    var crowds = memory.readCrowds(team)
    crowds.biggest.crowd = hugeCrowd
    memory.writeCrowds(team, crowds)
    memory.noteAnswer(HumanId(0), team, applied)
  memory.noteAnswer(HumanId(1), teams.ordinary, refused)
  memory.noteAnswer(HumanId(1), ClubId(701), refused)
  memory.noteAnswer(HumanId(2), ClubId(700), applied)

proc choose(pages: Pair; menus: MenuDays; team: ClubId; where: string) =
  ## Find a team in the list for new managers, and click it.
  template game: untyped = menus.world.game
  let place = game.listTeams(game.requestVacantTeam(game.humans.len + 1)).find(team)
  if place >= teamsPerPage:
    pages.press(firstPageTarget + place div teamsPerPage, where & ", the page")
  pages.press(place mod teamsPerPage, where)

proc sign(pages: Pair; menus: MenuDays; team: ClubId; firstName, secondName: string) =
  ## Choose a team, and give a name.
  pages.choose(menus, team, "the team of " & secondName)
  pages.press(yes, "sure, " & secondName)
  pages.enter(firstName, "the first name of " & secondName)
  pages.enter(secondName, "the second name of " & secondName)

proc join(pages: Pair; menus: MenuDays; team: ClubId; firstName, secondName: string) =
  ## Let somebody lead a team from now on, and read the news about that.
  pages.sign(menus, team, firstName, secondName)
  while pages.ours.controlNumbers == @[doneControl]: pages.press(doneControl, "news, " & secondName)

proc letPeopleJoin(menus: MenuDays; go: proc (pages: Pair; menus: MenuDays)) =
  menus.walk("people join", addingManagersAt, addManagers, proc (pages: Pair) =
    go(pages, menus)
    pages.pressLast(doneControl, "enough"))

proc visitManagers(menus: MenuDays; look: proc (pages: Pair)) =
  ## Do something in the menu of managers, and leave it.
  menus.walk("managers", managersAt, showManagers, proc (pages: Pair) =
    look(pages)
    pages.pressLast(doneControl, "leaving the menu"))

proc press(pages: Pair; where: string; numbers: varargs[int]) =
  for number in numbers: pages.press(number, where & ", " & $number)

proc changeTheirMind(pages: Pair; menus: MenuDays; team: ClubId) =
  ## Begin to join at a team, and stop at each step.
  pages.choose(menus, team, "a team")
  pages.press(no, "not sure")
  pages.choose(menus, team, "a team")
  pages.press(yes, "sure")
  pages.escape("no first name")
  pages.choose(menus, team, "a team")
  pages.press(yes, "sure")
  pages.enter("Second", "the first name")
  pages.escape("no second name")

suite "new managers of a world":
  comparedTest "join in the middle of a game":
    for (path, prepare) in {severalManagers.makePath: prepareForPeople,
                            seasonFolder / "1998-02": proc (memory: OriginalMemory) =
                              memory.employ("Arsenal")}:
      let menus = newMenuDays(path, prepare)
      menus.letPeopleJoin(proc (pages: Pair; menus: MenuDays) =
        let teams = menus.world.game.findTeams
        for number in [0, doneControl]: pages.press(number, "a team that is taken")
        pages.changeTheirMind(menus, teams.ordinary)
        pages.join(menus, teams.ordinary, "john", "SMITH")
        pages.join(menus, teams.withPlayer, "Late", "Person"))
      menus.close

  comparedTest "join a team that has had no manager for some days":
    # Who was there before is forgotten then, and the days are not counted any more.
    let menus = newMenuDays(State.mainMenu.makePath, proc (memory: OriginalMemory) =
      let team = memory.readGame.findTeams.ordinary
      var club = memory.readClub(team)
      var manager = memory.readManager(club.manager.get)
      manager.club = none(ClubId)
      memory.writeManager(club.manager.get, manager)
      (club.lastManager, club.manager, club.daysVacant) = (club.manager, none(ManagerId), 3)
      memory.writeClub(team, club))
    menus.letPeopleJoin(proc (pages: Pair; menus: MenuDays) =
      for id, club in menus.world.game.clubs:
        if club.daysVacant == 3: pages.join(menus, id, "Second", "Person"))
    menus.close

  comparedTest "join before a game begins":
    let menus = newMenuDays(unattended.makePath, proc (memory: OriginalMemory) =
      memory.prepareForPeople
      memory.waitForPlayer)
    menus.letPeopleJoin(proc (pages: Pair; menus: MenuDays) =
      let teams = menus.world.game.findTeams
      for i in 1 .. 2: pages.press(doneControl, "nobody")
      pages.join(menus, teams.ordinary, "First", "Person")
      pages.join(menus, teams.withPlayer, "Second", "Person"))
    menus.close

  comparedTest "cannot lead a country under any name but that of its manager":
    let menus = newMenuDays(State.mainMenu.makePath)
    menus.letPeopleJoin(proc (pages: Pair; menus: MenuDays) =
      let team = menus.world.game.findTeams.national
      let manager = menus.world.game.managers[menus.world.game.clubs[team].manager.get]
      pages.join(menus, team, manager.firstName, "Person")
      pages.join(menus, team, "Second", manager.secondName)
      check menus.world.game.humans.len == 1
      pages.join(menus, team, manager.firstName, manager.secondName))
    check menus.world.game.humans.len == 2
    menus.close

  comparedTest "are not more than there is room for":
    for (place, count) in [(humanCountAt, mostHumans), (humanCountAt, mostHumans - 1),
                           (managerCountAt, mostWithLittleSpace),
                           (managerCountAt, mostWithLittleSpace - 1)]:
      let menus = newMenuDays(State.mainMenu.makePath, proc (memory: OriginalMemory) =
        if place == humanCountAt: memory.write(place, uint8(count))
        else: memory.write(place, int16(count)))
      let team = menus.world.game.findTeams.ordinary
      menus.walk($count, addingManagersAt, addManagers, proc (pages: Pair) =
        if count == mostWithLittleSpace:
          pages.choose(menus, team, "a team")
          pages.pressLast(doneControl, "too many managers")
          return
        if count == mostHumans:
          pages.choose(menus, team, "a team")
          pages.press(doneControl, "too many people")
        else: pages.join(menus, team, "Last", "Person")
        pages.pressLast(doneControl, "enough"))
      menus.close

suite "the menu of managers of a world":
  comparedTest "sends one on holiday and back":
    let menus = newMenuDays(State.mainMenu.makePath)
    menus.visitManagers(proc (pages: Pair) =
      for answer in [no, yes, no, yes]: pages.press("holiday", ord(holidayItem), answer))
    menus.close

  comparedTest "speaks to somebody without a name":
    let menus = newMenuDays(State.mainMenu.makePath, takeNames)
    menus.visitManagers(proc (pages: Pair) =
      for answer in [yes, no]: pages.press("holiday", ord(holidayItem), answer))
    menus.close
    for item in [resignItem, retireItem]:
      let menus = newMenuDays(State.mainMenu.makePath, takeNames)
      menus.visitManagers(proc (pages: Pair) =
        pages.press($item, ord(item), no, ord(item), yes, doneControl))
      menus.close

  comparedTest "lets one resign, and then retire":
    let menus = newMenuDays(State.mainMenu.makePath)
    menus.visitManagers(proc (pages: Pair) =
      pages.press("resigning", ord(resignItem), yes, doneControl)
      pages.press("nobody has a team", ord(resignItem), doneControl, ord(holidayItem), doneControl)
      pages.press("retiring", ord(retireItem), yes)
      pages.press("nobody is left", ord(retireItem), doneControl))
    menus.close

  comparedTest "retires each of several":
    for retired in 0 .. 2:
      let menus = newMenuDays(severalManagers.makePath, prepareForPeople)
      menus.visitManagers(proc (pages: Pair) =
        if retired == 1: # their team stays, but the last of them has left theirs
          pages.press("resigning", ord(resignItem), 2, yes, doneControl)
        pages.press("nobody retires", ord(retireItem), doneControl)
        pages.press("changing one's mind", ord(retireItem), retired, no)
        pages.press("retiring", ord(retireItem), retired, yes)
        if pages.ours.controlNumbers == @[doneControl]: pages.press(doneControl, "resigned")
        pages.press("those who are left", ord(retireItem), doneControl)
        pages.press(ord(holidayItem), "a holiday")
        if pages.ours.has(doneControl): pages.press(0, "choosing a team")
        pages.press(yes, "a holiday, yes"))
      menus.close

  comparedTest "asks about the holiday of who leads a country":
    let menus = newMenuDays(State.mainMenu.makePath, proc (memory: OriginalMemory) =
      let game = memory.readGame
      let team = prepared_teams.findTeam(game, "England")
      let id = game.humans[HumanId(0)].manager
      var (manager, country) = (game.managers[id], game.clubs[team])
      (manager.nationalTeam, country.manager) = (some(team), some(id))
      memory.writeManager(id, manager)
      memory.writeClub(team, country))
    menus.visitManagers(proc (pages: Pair) =
      pages.press("a holiday", ord(holidayItem), 0, yes)
      pages.press("resigning", ord(resignItem), 0, yes, doneControl)
      pages.press("retiring", ord(retireItem), no, ord(retireItem), yes, doneControl))
    menus.close

# --- Tables of managers ---
# The tables of managers and the hall of fame in a world, against the original's.

const
  tables = [reputationsItem, pointsItem, jobNewsItem]
  (previousPage, nextPage) = (0, 1)
  (firstManager, firstClub) = (10, 22)
  pagesToSee = 8 ## as many as the table of jobs has here
  allPages = 34
  contentAt = [0x2C'u32, 0x2E, 0x30] ## in a club: how content the board was, and is
  edges = [74, 75, 124, 125, 149, 150, 174, 175] ## of the words for reputations

proc givePoints(memory: OriginalMemory) =
  ## Let some have points, two of them as many, and some lead a country and a club.
  memory.waitForPlayer
  let game = memory.readGame
  for id, manager in game.managers:
    var changed = manager
    if int(id) mod 7 == 3: changed.points = int(id) mod 90 - 20
    if manager.human.isSome: changed.points = 30000 * (int(manager.human.get) + 9)
    if int(id) mod 5 == 1 and manager.club.isSome:
      changed.nationalTeam = game.clubs[manager.club.get].nation
    if changed != manager: memory.writeManager(id, changed)

proc unsettle(memory: OriginalMemory) =
  ## Let the boards be content or not, some clubs be second teams, and reputations be all kinds.
  memory.waitForPlayer
  let game = memory.readGame
  for id, club in game.clubs:
    var changed = club
    if int(id) mod 11 == 2: changed.isReserveTeam = true
    if int(id) mod 13 == 5: changed.isUnder21 = true
    memory.writeClub(id, changed)
    let isHuman = club.manager.isSome and game.managers[club.manager.get].human.isSome
    let content = if isHuman: 2990'i16 # so that they are not on the first page
                  else: [1000'i16, 1500, 2999, 3000][int(id) mod 4]
    for place in contentAt: memory.write(id.placeOf.address + place, content)
  for id, manager in game.managers:
    var changed = manager
    changed.reputation = edges[int(id) mod edges.len]
    if manager.human.isNone: memory.writeManager(id, changed)

proc turnPages(pages: Pair; item: ManagersItem; back = pagesToSee) =
  ## Turn the pages of a table a few times forward and then back, past both ends of a short one.
  pages.press(ord(item), $item)
  if not pages.ours.has(nextPage): # there is only a message
    pages.press(doneControl, $item & ", done")
    return
  for (direction, count) in [(nextPage, pagesToSee), (previousPage, back)]:
    for step in 1 .. count: pages.press(direction, $item & ", " & $direction & " for time " & $step)
  pages.press(doneControl, $item & ", done")

proc visit(path: string; prepare: proc (memory: OriginalMemory); look: proc (pages: Pair)) =
  ## Go to the menu of managers, and do something there.
  let menus = newMenuDays(path, prepare)
  menus.walk(path, managersAt, showManagers, proc (pages: Pair) =
    look(pages)
    pages.pressLast(doneControl, "leaving"))
  menus.close

suite "the tables of managers of a world":
  comparedTest "are the original's":
    for path in [State.mainMenu.makePath, severalManagers.makePath, seasonFolder / "1998-01",
                 seasonFolder / "1998-06"]:
      visit(path, waitForPlayer, proc (pages: Pair) =
        for item in tables: pages.turnPages(item))

  comparedTest "lead to managers and clubs":
    visit(State.mainMenu.makePath, waitForPlayer, proc (pages: Pair) =
      for item in [reputationsItem, jobNewsItem]:
        pages.press(ord(item), $item)
        for first in [firstManager, firstClub]:
          var number = first
          while not pages.ours.has(number): inc number # not each row has both
          pages.press(number, "to number " & $number)
          pages.press(doneControl, "back from number " & $number)
        pages.press(doneControl, $item & ", done"))

  comparedTest "are the original's when many have points":
    visit(severalManagers.makePath, givePoints, proc (pages: Pair) =
      for item in tables: pages.turnPages(item)
      pages.press(ord(pointsItem), "points")
      check pages.ours.controlNumbers.len > 3
      pages.press(doneControl, "points, done"))

  comparedTest "are the original's for all kinds of reputations and boards":
    visit(severalManagers.makePath, unsettle, proc (pages: Pair) =
      for item in [reputationsItem, jobNewsItem]: pages.turnPages(item, back = allPages))

suite "the hall of fame of a world":
  comparedTest "has the people who play in their places":
    visit(severalManagers.makePath, givePoints, proc (pages: Pair) =
      pages.press(ord(hallOfFameItem), "hall of fame")
      pages.press(doneControl, "hall of fame, done"))

# --- Pages about managers and players ---
# What people decide on pages about managers and players of a world, against that in the original:
# the same pages, and the same game afterwards.

const
  someManagers = 97
  mostJobs = 2 ## that are asked for
  mostTries = 10 ## to ask for each

proc newMeeting(prepare: proc (memory: OriginalMemory) = nil): TeamVisit =
  ## A day of several people who play.
  newTeamVisit(severalManagers, prepare)

proc showCareers(meeting: TeamVisit) =
  ## Look at some managers, and at all persons.
  let (game, teamPages) = (meeting.world.game, meeting.parts.teamPages)
  var managers = game.humans.items.mapIt(it.manager)
  for number in countup(0, game.managers.len - 1, someManagers): managers.add ManagerId(number)
  for manager in managers:
    let id = manager
    meeting.days.compareStep("manager " & $int(id), showCareerAt,
                             proc () = teamPages.showManager(id), @[(eax, int(id))],
                             some(int(id)))

proc apply(meeting: TeamVisit; team: ClubId; seed: int) =
  ## Let somebody ask a team for a job, or change their mind.
  let where = "an application, " & $seed
  meeting.openSquad(team, where, proc (pages: Pair) =
    pages.walkAndLeave(ord(applyButton), seed, where))
  meeting.compareGames(where)

proc decide(meeting: TeamVisit; player: PlayerId; action: PlayerAction; seed: int) =
  ## Let somebody do something with a player.
  let where = $action & ", " & $seed
  meeting.openPlayer(player, where, proc (pages: Pair) =
    pages.walkAndLeave(ord(action), seed, where))
  meeting.compareGames(where)

func listVacant(game: Game): seq[ClubId] =
  ## The first teams without a manager.
  result = @[]
  for id, club in game.clubs:
    if game.isPlayed(id) and club.manager.isNone and not club.isReserveTeam:
      result.add id
      if result.len == mostJobs: return

func listOwnPlayers(world: World): seq[PlayerId] =
  ## Everybody whom a person leads.
  result = @[]
  for person in world.game.humans.items:
    result.add toSeq(world.game.clubs[world.game.managers[person.manager].club.get].squadPlayers)

suite "the pages of a world about managers and deals":
  comparedTest "show what managers have done":
    let meeting = newMeeting()
    meeting.showCareers
    meeting.close

  comparedTest "take applications for jobs":
    let meeting = newMeeting()
    let teams = meeting.game.listVacant
    for i, team in teams:
      for seed in 1 .. mostTries: meeting.apply(team, i * mostTries + seed) # some ask twice
    # They ask in the order of the teams.
    check meeting.world.desks.items.anyIt(it.applications.len == teams.len)
    meeting.close

  comparedTest "let somebody call up players for a country":
    let meeting = newMeeting(leadCountry)
    let members = meeting.world.game.listGoodOnes
    for seed in 1 .. 8: meeting.decide(members[seed], callUp, seed)
    check meeting.game.clubs[meeting.game.findCountry].squadSize > 2
    meeting.close

  comparedTest "let somebody make an offer for a player":
    let meeting = newMeeting()
    let ownPlayers = meeting.world.listOwnPlayers
    for seed in 1 .. 6:
      meeting.decide(PlayerId(137 * seed), buy, seed)
      meeting.decide(ownPlayers[3 * seed], buy, seed)
    check meeting.world.deals.len > 2
    meeting.close

  comparedTest "let somebody decide about an own player":
    let meeting = newMeeting()
    let ownPlayers = meeting.world.listOwnPlayers
    let before = ownPlayers.mapIt(meeting.game.players[it].transferStatus)
    for seed in 1 .. 16: meeting.decide(ownPlayers[3 * seed], manage, seed)
    check ownPlayers.mapIt(meeting.game.players[it].transferStatus) != before
    meeting.close
