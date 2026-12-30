## All menus of a world beside the original's, for somebody who goes through them.

import app/player_input
import std/options
import known_runs, led_years, pairs, player, watched_days, world_days
import ../host/[addresses, computer, devices, processor]
import original_saves/original_memory
import play/[doors, whole_game]
import play/menus/[main_menu, menus]
import sim/lists

type MenuDays* = object
  days*: WorldDays
  parts*: GameParts

const
  competitionsAt* = 0x109D8'u32
  managersAt* = 0x11DD8'u32
  optionsAt* = 0x12568'u32
  transfersAt* = 0x12194'u32
  addingManagersAt* = 0x4663C'u32
  escapeAt = 0x13A34'u32 ## The player has pressed the key while the front menu was open.

proc waitForPlayer*(memory: OriginalMemory) = memory.write(settingUpAt, 1'u8)
  ## Let pages stay open though nobody plays.

proc leaveOutFanClub(memory: OriginalMemory) =
  ## ChampyToo has no button for it. Those of the original are in one text, which ends before it
  ## here.
  const fanClubAt = 0xE27FF'u32.listed ## where "|CM Fan Club" begins
  memory.write(fanClubAt, 0'u8)

proc letEscape(days: WorldDays; doors: Doors) =
  ## Let the Escape key lead back to the front menu of the world too.
  let screen = days.screen
  screen.onReaching(escapeAt, recall)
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
    memory.leaveOutFanClub
    if prepare != nil: prepare(memory))
  if not isAlone(): days.hosted.mendSlips
  if watch != nil: days.showOn(watch)
  result = MenuDays(days: days, parts: days.openParts)
  days.letEscape(result.parts.doors)

template world*(menus: MenuDays): untyped = menus.days.world

proc walk*(menus: MenuDays; where: string; listing: Address;
           own: proc (menus: Menus) {.nimcall, gcsafe.}; walk: proc (pages: Pair)) =
  ## Open a page in both, go through it, and compare the games. The walk has to end it.
  menus.days.compareWalk(where, listing, proc () = menus.parts.menus.own, walk)

proc openMainMenu*(menus: MenuDays): Player =
  ## Open it in both. Returns whoever sits before that of the world.
  let ours = new Option[Player]
  menus.days.walkStep("the main menu", proc () = discard menus.days.hosted.call(mainMenuAt, []),
                      proc () = menus.parts.menus.showMainMenu,
                      proc (pages: Pair) = ours[] = some(pages.ours))
  ours[].get

proc close*(menus: MenuDays) = menus.days.close

proc pressLast*(pages: Pair; number: int; where: string) =
  ## Press what ends all that was opened.
  if pages.press(number, where).isNone:
    raise newException(Mismatch, where & ": the page is still there")

proc visit*(pages: Pair; numbers: Slice[int]; where: string; skipped: seq[int] = @[]) =
  ## Press each of these buttons that the menu has, and leave the page that it opens.
  for number in numbers:
    if number in skipped or not pages.ours.has(number): continue
    pages.press(number, where & ", button " & $number)
    pages.press(doneControl, where & ", button " & $number & ", done")

proc noteCompetitions*(menus: MenuDays): tuple[hosted, own: ref seq[CompetitionId]] =
  ## Note which competitions are opened, instead of showing them.
  let (hosted, own) = (new seq[CompetitionId], new seq[CompetitionId])
  menus.parts.doors.openCompetition = proc (id: CompetitionId) = own[].add id
  if not isAlone():
    menus.days.hosted.onReaching(competitionPageAt, proc (computer: Computer) =
      hosted[].add CompetitionId(computer.processor[eax] and 0xFFFF)
      computer.returnFromRoutine)
  (hosted, own)

proc enter*(pages: Pair; text, where: string) =
  ## Type a text where the page asks for one.
  discard pages.act(where, proc (player: Player) = player.typeText(text))

proc escape*(pages: Pair; where: string) =
  discard pages.act(where, proc (player: Player) =
    player.computer.input.pressKey(escapeKey.toBios)
    player.wait)
