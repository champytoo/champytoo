## The port's pages of transfers against the original's.

import std/[options, os, sets, strutils]
import host/[computer, live_game, processor, transfers_bridge, original_fonts]
import io/game_files
import mode/transfers
import original_saves/[addresses, original_memory]
import sim/[games, transfers]
import ui/[display, game_fonts, page]
import pairs, player, states, suites

const
  laterMonth = seasonFolder / "1997-10" ## with more transfers, and without a manager
  mostListedPages = 3 ## how far to turn, which can be too far
  firstPlayerControl = 10
  arsenal = 592
  teamStep = 211
  firstRealTeam = 5
  monthCount = 12
  mostCountries = 8 ## as many as the menu has room for
  nobodyLeavesAt = 0xA44965'u32.listed ## or pages without a manager close by themselves
  playedAt = 0xA448FB'u32.listed ## for each country, one byte
  transfersAt = 0xF9850'u32.listed
  transferSize = 0x15
  transferCountAt = 0xA3AF26'u32.listed
  manyTexts = 1000
  clubCountAt = 0xA3AF6A'u32.listed
  extraReputationsAt = 0x58529E'u32.listed ## one byte in each club
  clubSize = 0x5BA

type Reader = ref object of Display
  ## Somebody who goes from a list to the page of a player and comes back. Meanwhile the club has
  ## changed, as it does when they put the player on the transfer list.
  game: ref Game
  team: ClubId
  titles: HashSet[string]
  others: seq[string]
  asked: int

method show(reader: Reader; page: Page) =
  for stroke in page.strokes:
    if stroke.kind == textStroke and stroke.size == title: reader.titles.incl stroke.text

method ask(reader: Reader; ignored: Option[int]): int =
  inc reader.asked
  if reader.asked > 1: return doneControl
  var club = reader.game.clubs[reader.team]
  club.englishLongName = club.englishLongName & "" # a text of its own, as after a visit there
  reader.game.clubs[reader.team] = club
  for _ in 1 .. manyTexts: reader.others.add repeat('x', club.englishLongName.len) # in the old room
  firstPlayerControl

proc waitForPlayer(memory: OriginalMemory) = memory.write(nobodyLeavesAt, 1'u8)

proc varyTransfers(memory: OriginalMemory) =
  ## Give every transfer another day, kind and fee than it had, so that every sort is there.
  memory.waitForPlayer
  for i in 0 ..< int(memory.read(transferCountAt, int16)):
    let start = transfersAt + uint32(i * transferSize)
    memory.write(start + 0x1, uint8(1 + 7 * i mod 28))
    memory.write(start + 0xA, uint8(i mod 7))
    memory.write(start + 0x13, uint8(i mod 5 == 0))
    memory.write(start + 0x14, uint8(i mod 3 == 0))
  for i in 0 ..< int(memory.read(clubCountAt, int16)):
    memory.write(extraReputationsAt + uint32(i * clubSize), uint8(i mod 3))

proc open[T: State | string](snapshot: T; prepare: proc (memory: OriginalMemory)): Pair =
  result = newPair(snapshot, prepare)
  result.ignoresAnswers = true

proc turnPages(pair: Pair; previous, next: int; where: string) =
  ## To the last page of a list and further, and back.
  if not pair.original.has(firstPlayerControl): return
  for i in 1 .. mostListedPages: pair.press(next, where & ", next " & $i)
  for i in 1 .. mostListedPages: pair.press(previous, where & ", previous " & $i)

proc checkMenu(pair: Pair) =
  ## Each list from the menu, a player's page, and the buttons that need a manager.
  pair.begin(showMenuAt, noRegisters, "the menu")
  for page in TransferPage:
    let where = "from the menu: " & $page
    if pair.original.has(ord(page)):
      pair.press(ord(page), where)
      if page >= latestTransfers and pair.original.has(firstPlayerControl):
        pair.press(firstPlayerControl, where & ", player")
        pair.press(doneControl, where & ", player, done")
      pair.press(doneControl, where & ", done")
  require pair.press(doneControl, "leaving the menu").isSome
  pair.compareEverything

proc checkMenuSizes(pair: Pair) =
  ## The menu with each number of buttons that it can have.
  for count in 1 .. mostCountries:
    for player in [pair.original, pair.port]:
      player.computer.memory.write(playedAt + uint32(count - 1), 1'u8)
    pair.begin(showMenuAt, noRegisters, "the menu with " & $count & " countries")
    require pair.press(doneControl, "leaving it").isSome
  pair.compareEverything

proc checkMonths(pair: Pair) =
  ## Every list in every month, there and back.
  for list in MonthlyList:
    let where = $list
    pair.begin(showMonthsAt, {eax: ord(list)}, where)
    pair.turnPages(2, 3, where)
    for i in 1 .. monthCount + 1: pair.press(0, where & ", month before " & $i)
    for i in 1 .. monthCount + 2: pair.press(1, where & ", month after " & $i)
    require pair.press(doneControl, where & ", done").isSome
  pair.compareEverything

proc checkLatest(pair: Pair) =
  pair.begin(showLatestAt, noRegisters, "the latest")
  pair.turnPages(0, 1, "the latest")
  require pair.press(doneControl, "the latest, done").isSome
  pair.compareEverything

proc checkTeams(pair: Pair) =
  ## Who came to and left Arsenal and teams from everywhere.
  proc check(team: int) =
    let where = "team " & $team
    pair.begin(showTeamAt, {eax: team}, where)
    pair.turnPages(1, 2, where)
    pair.press(0, where & ", out")
    pair.turnPages(1, 2, where & ", out")
    pair.press(0, where & ", in")
    require pair.press(doneControl, where & ", done").isSome
  check(arsenal)
  let count = int(pair.original.computer.memory.read(clubCountAt, int16))
  for team in countup(firstRealTeam, count - 1, teamStep): check(team)
  pair.compareEverything

suite "the pages of transfers":
  test "are the original's in the first weeks":
    open(matchDay, waitForPlayer).checkMenu
    open(matchDay, waitForPlayer).checkMenuSizes

  test "need a person for some of the menu":
    open(unattended, waitForPlayer).checkMenu

  for prepare in [waitForPlayer, varyTransfers]:
    test "have the original's lists" & (if prepare == varyTransfers: ", varied" else: ""):
      open(matchDay, prepare).checkMonths
      open(matchDay, prepare).checkLatest
      open(matchDay, prepare).checkTeams

  test "are the original's later in the season":
    if not fileExists(laterMonth): skip()
    else:
      open(laterMonth, waitForPlayer).checkMenu
      open(laterMonth, waitForPlayer).checkMonths
      open(laterMonth, waitForPlayer).checkTeams

  test "give each month its right year":
    const today = CalendarMonth(year: 1998, month: 3)
    for (steps, step, month, year) in [(1, 1, 4, 1997), (9, 1, 12, 1997), (10, 1, 1, 1998),
                                       (12, 1, 3, 1998), (2, -1, 1, 1998), (3, -1, 12, 1997),
                                       (11, -1, 4, 1997)]:
      var shown = today
      for _ in 1 .. steps: shown = turnMonth(today, shown, step)
      check shown == CalendarMonth(year: year, month: month)

suite "a list of transfers that stays open":
  test "keeps the name of the club while the club changes":
    let computer = restore(matchDay).computer
    var game: ref Game
    new game
    game[] = computer.memory.readGame
    let name = game.clubs[ClubId(arsenal)].englishLongName & ""
    game.clubs[ClubId(arsenal)].englishLongName = name & "" # which has no more room than it needs
    let reader = Reader(lettering: openGameFiles(gameFolder).readOriginalFonts.measure, game: game,
                        team: ClubId(arsenal))
    reader.showTeamTransfers(game[], @[], reader.team)
    check reader.titles == [name].toHashSet
