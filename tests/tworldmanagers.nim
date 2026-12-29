## What people who play do about their jobs, in a world and in the original: they join, go on
## holiday, resign and retire.

import std/[options, os]
import app/player_input
import host/[computer, input, live_game, live_jobs, live_records]
import busy_clubs, fixture_walks, known_runs, menu_days, pairs, player, states, suites, world_days
import play/managers/[manager_pages, new_managers]
import original_saves/[game_reader, original_memory]
import sim/[clubs, teams]
import sim/teams/team_kinds
import ui/[menus, team_choice]
import sim/managers/manager_years as joining
import world/worlds except Player

const
  (yes, no) = (1, 0)
  humanCountAt = 0xA4495A'u32.listed
  managerCountAt = 0xA3AF30'u32.listed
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

proc enter(pages: Pair; text, where: string) =
  discard pages.act(where, proc (player: Player) = player.typeText(text))

proc escape(pages: Pair; where: string) =
  discard pages.act(where, proc (player: Player) =
    player.computer.input.pressKey(escapeKey.toBios)
    player.wait)

proc sign(pages: Pair; menus: MenuDays; team: ClubId; firstName, secondName: string) =
  ## Choose a team, and give a name.
  pages.choose(menus, team, "the team of " & secondName)
  pages.press(yes, "sure, " & secondName)
  pages.enter(firstName, "the first name of " & secondName)
  pages.enter(secondName, "the second name of " & secondName)

proc join(pages: Pair; menus: MenuDays; team: ClubId; firstName, secondName: string) =
  ## Let somebody lead a team from now on, and read the news about that.
  pages.sign(menus, team, firstName, secondName)
  while pages.port.controlNumbers == @[doneControl]: pages.press(doneControl, "news, " & secondName)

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
        if pages.port.controlNumbers == @[doneControl]: pages.press(doneControl, "resigned")
        pages.press("those who are left", ord(retireItem), doneControl)
        pages.press(ord(holidayItem), "a holiday")
        if pages.port.has(doneControl): pages.press(0, "choosing a team")
        pages.press(yes, "a holiday, yes"))
      menus.close

  comparedTest "asks about the holiday of who leads a country":
    let menus = newMenuDays(State.mainMenu.makePath, proc (memory: OriginalMemory) =
      let game = memory.readGame
      let team = fixture_walks.findTeam(game, "England")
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
