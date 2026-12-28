## What the menus lead to, from the port's world against the original's memory.
## The port's pages and rules are in both: only what they are told and change is compared.
## `tworldawards`, `tbestplayers`, `ttransfers`, `tboards` and `tnewmanagers` compare them with
## the original's.

import std/[options, os, sequtils]
import host/[computer, hosted_world, live_jobs, live_records, new_players_bridge,
             original_front_office, page_display, slot_index]
import io/official_files
import mode/[front_office, manager_menu]
import offices/[doors, own_front_office]
import original_saves/[addresses, game_reader, original_memory]
import sim/[clubs, new_managers, team_kinds, teams]
import ui/[main_menu, start_menu, team_choice]
import differences, offices as office_pairs
import fixture_walks, pairs, states, suites
import world/game_store
import world/worlds except Player
from player import Player, controlNumbers, doneControl, gameFolder, newFolder, perform, typeText

const
  (yes, slot) = (1, 1)
  seasonsBegunAt = 0xA44978'u32.listed
  hugeCrowd = 99_999
  liverpool = "Liverpool"

type Fronts = tuple[hosted, own: FrontOffice]

proc newFronts(offices: Offices; doors = newDoors()): Fronts =
  let store = newGameStore(newFolder())
  store.open(openOfficial(gameFolder))
  store.slot = some(SlotNumber(slot))
  store.name(slot, offices.hosted.memory.readSlotName(slot))
  result = (offices.hosted.newFrontOffice(offices.hosted.newHostDisplay),
            offices.world.newFrontOffice(store, offices.screen.newHostDisplay, doors))
  for office in result.fields: office.overflowsTrust = true

proc open(offices: Offices; fronts: Fronts; where: string;
          work: proc (office: FrontOffice) {.gcsafe.}): Answer {.discardable.} =
  ## Let both offices do the same.
  offices.doBoth(where, hosted = proc () = work(fronts.hosted), own = proc () = work(fronts.own))

proc leave(offices: Offices; where: string) =
  if offices.pages.press(doneControl, where & ", the end").isNone:
    raise newException(Mismatch, where & ": the page is still there")

proc lookAtAll(offices: Offices; fronts: Fronts; where: string; controls: openArray[int];
               work: proc (office: FrontOffice) {.gcsafe.}) =
  ## Open some pages, press each of these that is there, and leave what opens then.
  offices.open(fronts, where, work)
  for number in controls:
    let there = offices.pages.port.controlNumbers
    if number notin there: continue
    offices.pages.press(number, where & ", " & $number)
    if offices.pages.port.controlNumbers != there and
        doneControl in offices.pages.port.controlNumbers:
      offices.pages.press(doneControl, where & ", back from " & $number)
  offices.leave(where)

proc lookAtTable(offices: Offices; fronts: Fronts; competition: FamousCompetition) =
  ## The tables of the best players in a competition.
  let id = offices.world.game.famous[competition]
  offices.lookAtAll(fronts, "the players of " & $competition, toSeq(0 .. 4),
                    proc (office: FrontOffice) = office.openPlayerTables(id))

proc chooseVacant(offices: Offices; team: ClubId; where: string) =
  ## Find a team in the list for new managers, and click it.
  let game = offices.world.game
  let place = game.listTeams(game.requestVacantTeam(game.humans.len + 1)).find(team)
  if place >= teamsPerPage:
    offices.pages.press(firstPageTarget + place div teamsPerPage, where & ", the page")
  offices.pages.press(place mod teamsPerPage, where)

proc addPerson(offices: Offices; team: ClubId; firstName, secondName: string) =
  ## Let somebody join who leads a team from now on.
  let where = secondName & " joins"
  offices.pages.press(ord(addItem), where)
  offices.chooseVacant(team, where & ", the team")
  offices.pages.press(yes, where & ", sure")
  for i in 0 .. 1:
    let name = [firstName, secondName][i]
    offices.pages.act(where & ", " & name, proc (player: Player) = player.typeText(name))
  while 0 notin offices.pages.port.controlNumbers: # there are records first
    offices.pages.press(doneControl, where & ", a record")
  offices.pages.press(doneControl, where & ", enough")

proc press(offices: Offices; where: string; numbers: varargs[int]) =
  for number in numbers: offices.pages.press(number, where & ", " & $number)

func findTeams(game: Game): tuple[ordinary, withPlayer: ClubId] =
  ## One whose manager still plays, and another one.
  result = (ordinary: ClubId(0), withPlayer: ClubId(0))
  for id, club in game.clubs:
    if club.manager.isNone or club.division.isNone or not game.isPlayed(id): continue
    let manager = game.managers[club.manager.get]
    if manager.human.isSome: continue
    if manager.player.isSome: result.withPlayer = id else: result.ordinary = id

proc prepareForPeople(memory: OriginalMemory) =
  ## Let records count, and somebody have said something about jobs.
  memory.write(seasonsBegunAt, 5'u8)
  let teams = memory.readGame.findTeams
  for team in [teams.ordinary, teams.withPlayer]:
    var crowds = memory.readCrowds(team)
    crowds.biggest.crowd = hugeCrowd
    memory.writeCrowds(team, crowds)
    memory.noteAnswer(HumanId(0), team, applied)
  memory.noteAnswer(HumanId(1), teams.ordinary, refused)
  memory.noteAnswer(HumanId(1), ClubId(701), refused)
  memory.noteAnswer(HumanId(2), ClubId(700), applied)

proc fillUp(offices: Offices; team: ClubId) =
  ## Let a team get players who are made up. Nothing of the port does that in a world yet.
  let (hosted, screen) = (offices.hosted, offices.screen)
  offices.doBoth("a full team", hosted = proc () = hosted.fillUpTeam(team, isForMatch = false),
                 own = proc () = screen.fillUpTeam(team, isForMatch = false))
  offices.world[] = screen.readWorld[]
  offices.world.random = offices.luck

proc chooseTwice(office: FrontOffice; choices: ref seq[string]) =
  ## Choose a team, and then another one from where the list was left.
  var kind = representedTeams
  for i in 1 .. 2:
    let team = office.chooseTeam(kind)
    choices[].add $kind & " " & $team

proc openChoices(offices: Offices; fronts: Fronts): array[2, ref seq[string]] =
  ## Show the choice in both. The results come when the teams are chosen.
  let (first, second) = (new seq[string], new seq[string])
  offices.doBoth("teams", hosted = proc () = fronts.hosted.chooseTwice(first),
                 own = proc () = fronts.own.chooseTwice(second))
  [first, second]

proc save(offices: Offices; store: GameStore) =
  let office = offices.world.newFrontOffice(store, offices.screen.newHostDisplay, newDoors())
  offices.pages.port.perform(proc () = office.save(isSilent = false))

suite "the front office of a world":
  test "shows the awards, the best players, transfers and boards":
    let offices = newOffices(seasonFolder / "1998-06", proc (memory: OriginalMemory) =
      memory.employ("Arsenal", liverpool))
    let fronts = offices.newFronts
    for page in [monthlyAwardsPage, annualAwardsPage]:
      offices.open(fronts, $page, proc (office: FrontOffice) = office.open(page))
      for number in [1, 2, 5, 7]:
        if number in offices.pages.port.controlNumbers:
          offices.pages.press(number, $page & ", " & $number)
      offices.leave($page)
    offices.lookAtAll(fronts, "the transfers", toSeq(2 .. 12),
                      proc (office: FrontOffice) = office.open(transfersPage))
    for competition in [englishPremier, englishThird, uefaCup, worldCup, faCup]:
      offices.lookAtTable(fronts, competition)
    for name in ["Arsenal", liverpool, "Chelsea"]:
      let team = offices.world.game.findTeam(name)
      if offices.open(fronts, name, proc (office: FrontOffice) = office.openBoard(team)).isNone:
        offices.leave(name)
    check offices.findDifference == ""
    offices.close
  test "lets people come, go and be away":
    let offices = newOffices(severalManagers.makePath, prepareForPeople)
    let fronts = offices.newFronts
    let teams = offices.world.game.findTeams
    offices.open(fronts, "managers", proc (office: FrontOffice) = office.showManagers)
    offices.addPerson(teams.withPlayer, "Fourth", "Person")
    check offices.findDifference == ""
    offices.addPerson(teams.ordinary, "john", "SMITH")
    check offices.findDifference == ""
    offices.press("the holiday", ord(holidayItem), 1, yes)
    check offices.findDifference == ""
    offices.press("the resignation", ord(resignItem), 0, yes, doneControl)
    check offices.findDifference == ""
    offices.press("retiring", ord(retireItem), 1, yes, doneControl)
    check offices.findDifference == ""
    offices.press("reputations", ord(reputationsItem), doneControl)
    offices.press("the best of all games", ord(hallOfFameItem), doneControl)
    offices.leave("managers")
    offices.close
  test "lets somebody come in the middle of a season":
    let offices = newOffices(seasonFolder / "1998-02", proc (memory: OriginalMemory) =
      memory.employ("Arsenal"))
    let fronts = offices.newFronts
    let team = offices.world.game.findTeams.ordinary
    offices.open(fronts, "managers", proc (office: FrontOffice) = office.showManagers)
    offices.addPerson(team, "Late", "Person")
    offices.leave("managers")
    check offices.findDifference == ""
    offices.close
  test "tidies up, and chooses teams":
    let offices = newOffices(State.mainMenu.makePath)
    let fronts = offices.newFronts
    offices.fillUp(offices.world.game.findTeam("England"))
    check offices.world.filledTeams.len == 1
    offices.open(fronts, "the desk", proc (office: FrontOffice) =
      office.clearDesk
      office.noteTurn)
    check offices.world.game.lastTurn == offices.world.game.today
    check offices.findDifference == ""
    let choices = offices.openChoices(fronts)
    offices.press("teams", firstKindTarget + 1, 3, firstPageTarget + 1, 7)
    check choices[0][] == choices[1][]
    check choices[1][].len == 2
    offices.close
  test "saves the game in its place":
    let offices = newOffices(State.mainMenu.makePath)
    let store = newGameStore(newFolder())
    (store.slot, offices.world.lastSave) = (some(SlotNumber(slot)), none(Date))
    store.name(slot, "The Double")
    offices.save(store)
    check offices.world.lastSave == offices.world.game.today
    check findDifference(store.restore(slot), offices.world) == ""
    offices.close
