## The lists of transfers in a world, and the menu that leads to them, against the original's.

import std/os
import host/processor
import known_runs, menu_days, pairs, player, states, suites, world_days
import play/menus/transfer_menu
import play/transfers/transfers
import original_saves/[addresses, original_memory]
import sim/transfers/transfers as lists
import world/worlds except Player

const
  laterMonth = seasonFolder / "1997-10" ## with more transfers, and without a manager
  monthsAt = 0x8EA00'u32
  latestAt = 0x8F570'u32
  teamAt = 0x8FC54'u32
  mostListedPages = 3 ## how far to turn, which can be too far
  firstPlayer = 10
  arsenal = 592
  teamStep = 211
  firstRealTeam = 5
  monthCount = 12
  mostCountries = 8 ## as many as the menu has room for
  playedAt = 0xA448FB'u32.listed ## for each country, one byte
  transfersStart = 0xF9850'u32.listed
  transferSize = 0x15
  transferCountAt = 0xA3AF26'u32.listed
  clubCountAt = 0xA3AF6A'u32.listed
  extraReputationsAt = 0x58529E'u32.listed ## one byte in each club
  clubSize = 0x5BA

proc varyTransfers(memory: OriginalMemory) =
  ## Give every transfer another day, kind and fee than it had, so that every sort is there.
  memory.waitForPlayer
  for i in 0 ..< int(memory.read(transferCountAt, int16)):
    let start = transfersStart + uint32(i * transferSize)
    memory.write(start + 0x1, uint8(1 + 7 * i mod 28))
    memory.write(start + 0xA, uint8(i mod 7))
    memory.write(start + 0x13, uint8(i mod 5 == 0))
    memory.write(start + 0x14, uint8(i mod 3 == 0))
  for i in 0 ..< int(memory.read(clubCountAt, int16)):
    memory.write(extraReputationsAt + uint32(i * clubSize), uint8(i mod 3))

proc turnPages(pages: Pair; previous, next: int; where: string) =
  ## To the last page of a list and further, and back.
  if not pages.port.has(firstPlayer): return
  for i in 1 .. mostListedPages: pages.press(next, where & ", next " & $i)
  for i in 1 .. mostListedPages: pages.press(previous, where & ", previous " & $i)

proc lookAtMenu(menus: MenuDays) =
  ## Each list from the menu, the page of a player, and the buttons that need a manager.
  menus.walk("the menu", transfersAt, showTransferMenu, proc (pages: Pair) =
    for page in TransferPage:
      if not pages.port.has(ord(page)): continue
      pages.press(ord(page), $page)
      if page >= latestTransfers and pages.port.has(firstPlayer):
        pages.press(firstPlayer, $page & ", player")
        pages.press(doneControl, $page & ", player, done")
      pages.press(doneControl, $page & ", done")
    pages.pressLast(doneControl, "leaving"))

proc lookAtMenuSizes(menus: MenuDays) =
  ## The menu with each number of buttons that it can have.
  for count in 1 .. mostCountries:
    menus.days.vary(proc (memory: OriginalMemory) =
      memory.write(playedAt + uint32(count - 1), 1'u8))
    menus.walk("the menu with " & $count & " countries", transfersAt, showTransferMenu,
               proc (pages: Pair) = pages.pressLast(doneControl, "leaving"))

proc lookAtMonths(menus: MenuDays) =
  ## Every list in every month, there and back.
  let (world, display) = (menus.world, menus.days.display)
  for list in MonthlyList:
    let where = $list
    menus.days.comparePage(where, monthsAt, proc () =
      display.showMonths(world.game, world.transfers, TransferPage(list), keepsWrongYear = true),
      @[(eax, ord(list))], proc (pages: Pair) =
        pages.turnPages(2, 3, where)
        for i in 1 .. monthCount + 1: pages.press(0, where & ", month before " & $i)
        for i in 1 .. monthCount + 2: pages.press(1, where & ", month after " & $i))

proc lookAtLatest(menus: MenuDays) =
  let (world, display) = (menus.world, menus.days.display)
  menus.days.comparePage("the latest", latestAt,
                         proc () = display.showLatestTransfers(world.game, world.transfers), @[],
                         proc (pages: Pair) = pages.turnPages(0, 1, "the latest"))

proc lookAtTeam(menus: MenuDays; team: int) =
  ## Who came to a team, and who left it.
  let (world, display) = (menus.world, menus.days.display)
  let where = "team " & $team
  menus.days.comparePage(where, teamAt, proc () =
    display.showTeamTransfers(world.game, world.transfers, ClubId(team)),
    @[(eax, team)], proc (pages: Pair) =
      pages.turnPages(1, 2, where)
      pages.press(0, where & ", out")
      pages.turnPages(1, 2, where & ", out")
      pages.press(0, where & ", in"))

proc lookAtTeams(menus: MenuDays) =
  ## Arsenal and teams from everywhere.
  menus.lookAtTeam(arsenal)
  for team in countup(firstRealTeam, menus.world.game.clubs.len - 1, teamStep):
    menus.lookAtTeam(team)

suite "the transfers of a world":
  comparedTest "are listed as by the original in the first weeks":
    let menus = newMenuDays(matchDay.makePath, waitForPlayer)
    menus.lookAtMenu
    menus.lookAtMenuSizes
    menus.close

  comparedTest "need a person for some of the menu":
    let menus = newMenuDays(unattended.makePath, waitForPlayer)
    menus.lookAtMenu
    menus.close

  comparedTest "have the original's lists of every sort":
    for prepare in [waitForPlayer, varyTransfers]:
      let menus = newMenuDays(matchDay.makePath, prepare)
      menus.lookAtMonths
      menus.lookAtLatest
      menus.lookAtTeams
      menus.close

  comparedTest "are listed as by the original later in the season":
    let menus = newMenuDays(laterMonth, waitForPlayer)
    menus.lookAtMenu
    menus.lookAtMonths
    menus.lookAtTeams
    menus.close
