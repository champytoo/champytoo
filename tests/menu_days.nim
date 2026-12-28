## All menus of a world beside the original's, for somebody who goes through them.

import std/options
import host/[computer, controls, layout, processor]
import known_runs, led_years, lucky_display, mended_slips, pairs, player, world_days
import offices/[doors, front_office, main_menu, own_offices]
import original_saves/[addresses, original_memory]
import sim/lists

type MenuDays* = object
  days*: WorldDays
  offices*: OwnOffices

const
  mainMenuAt* = 0x106F4'u32
  competitionsAt* = 0x109D8'u32
  managersAt* = 0x11DD8'u32
  optionsAt* = 0x12568'u32
  transfersAt* = 0x12194'u32
  addingManagersAt* = 0x4663C'u32
  competitionPageAt = 0x2FC94'u32
  escape = 0x13A34'u32 ## The player has pressed the key while the front menu was open.
  isMenuOpenAt = 0xA44966'u32.listed
  settingUpAt = 0xA44965'u32.listed ## or pages without a manager close by themselves

proc waitForPlayer*(memory: OriginalMemory) = memory.write(settingUpAt, 1'u8)
  ## Let pages stay open though nobody plays.

proc letEscape(days: WorldDays; doors: Doors) =
  ## Let the Escape key lead back to the front menu of the world too.
  let screen = days.screen
  screen.onReaching(escape, recall)
  doors.untilBack = proc (action: proc () {.gcsafe.}) =
    screen.memory.write(isMenuOpenAt, 1'u8)
    screen.memory.writePageCounts(default(PageCounts))
    screen.untilRecalled(action)
    screen.memory.write(isMenuOpenAt, 0'u8)

proc newMenuDays*(path: string; prepare: proc (memory: OriginalMemory) = nil;
                  watch: Watch = nil): MenuDays =
  ## Both in the state of a snapshot, which `prepare` may change. Those are from inside of the front
  ## menu, which now opens anew. A `watch` sees all pages of the world.
  let days = newWorldDays(path, proc (memory: OriginalMemory) =
    memory.write(isMenuOpenAt, 0'u8)
    if prepare != nil: prepare(memory))
  if not isAlone(): days.hosted.mendSlips
  if watch != nil:
    days.screen.watch = watch
    days.display = days.screen.newLuckyDisplay(days.world)
  result = MenuDays(days: days, offices: days.openOffices)
  days.letEscape(result.offices.doors)

template world*(menus: MenuDays): untyped = menus.days.world

proc walk*(menus: MenuDays; where: string; listing: Address;
           own: proc (front: FrontOffice) {.nimcall, gcsafe.}; walk: proc (pages: Pair)) =
  ## Open a page in both, go through it, and compare the games. The walk has to end it.
  let front = menus.offices.front
  menus.days.compareWalk(where, listing, proc () = front.own, walk)

proc openMainMenu*(menus: MenuDays): Player =
  ## Open it in both. Returns whoever sits before that of the world.
  let port = new Option[Player]
  menus.days.walkStep("the main menu", proc () = discard menus.days.hosted.call(mainMenuAt, []),
                      proc () = menus.offices.front.showMainMenu,
                      proc (pages: Pair) = port[] = some(pages.port))
  port[].get

proc close*(menus: MenuDays) = menus.days.close

proc pressLast*(pages: Pair; number: int; where: string) =
  ## Press what ends all that was opened.
  if pages.press(number, where).isNone:
    raise newException(Mismatch, where & ": the page is still there")

proc visit*(pages: Pair; numbers: Slice[int]; where: string; skipped: seq[int] = @[]) =
  ## Press each of these buttons that the menu has, and leave the page that it opens.
  for number in numbers:
    if number in skipped or not pages.port.has(number): continue
    pages.press(number, where & ", button " & $number)
    pages.press(doneControl, where & ", button " & $number & ", done")

proc noteCompetitions*(menus: MenuDays): tuple[hosted, own: ref seq[CompetitionId]] =
  ## Note which competitions are opened, instead of showing them.
  let (hosted, own) = (new seq[CompetitionId], new seq[CompetitionId])
  menus.offices.doors.openCompetition = proc (id: CompetitionId) = own[].add id
  if not isAlone():
    menus.days.hosted.onReaching(competitionPageAt, proc (computer: Computer) =
      hosted[].add CompetitionId(computer.processor[eax] and 0xFFFF)
      computer.returnFromRoutine)
  (hosted, own)
