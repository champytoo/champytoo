## The port's page for choosing a team against the original's.

import std/[options, sequtils]
import original_saves/[addresses, original_memory]
import host/[computer, processor, snapshot, team_choice_bridge]
import pairs, player, states, suites

const
  kindAt = 0x4F00000'u32 ## where the original has nothing
  nothing = 0xFFFF
  kindCount = 7
  firstKindControl = 80
  secondPageControl = 51
  squadControl = 2 ## in the main menu
  arsenal = 592
  somePlayerNumber = 1
  countryCount = 9
  mostCountries = 3 ## that the game lets be played at once
  playedAt = 0xA448FB'u32.listed
  divisionCodesAt = 0xA44904'u32.listed
  divisionCodeCount = 79
  divisionCount = 24
  clubsAt = 0x585260'u32.listed
  clubSize = 0x5BA
  managerAt = 0x25
  england = 755
  humanTeamsKind = 8'u8 ## which no button is for
  holidayAt = 0x18CDC2'u32.listed

proc ask(pair: Pair; kind: uint8; only, excluded: int; where: string): Answer =
  for player in [pair.original, pair.port]: player.computer.memory.write(kindAt, kind)
  result = pair.begin(chooseTeamAt, {eax: int(kindAt), edx: only, ebx: excluded}, where)
  if result.isSome: require pair.isSame(kindAt, 1)

proc followRequest(pair: Pair; kind: uint8; only, excluded: int) =
  ## Ask for a team, look at the second page of the list, and choose the last team on it.
  let where = "kind " & $kind & " only " & $only & " except " & $excluded
  var answer = pair.ask(kind, only, excluded, where)
  if answer.isNone and pair.original.has(secondPageControl):
    answer = pair.press(secondPageControl, where & ", second page")
  if answer.isNone:
    let last = pair.original.controlNumbers.filterIt(it < 45).max
    require pair.press(last, where & ", a team").isSome
    require pair.isSame(kindAt, 1)

proc checkRequests(pair: Pair) =
  ## All that the original's own pages ask for.
  for (only, excluded) in [(nothing, nothing), (0, arsenal), (1, arsenal), (1, nothing)]:
    pair.followRequest(1, only, excluded)
  pair.followRequest(0, nothing, somePlayerNumber)

proc checkKinds(pair: Pair; where: string) =
  ## Go through the buttons for the kinds of teams, and leave.
  discard pair.ask(1, nothing, nothing, where)
  for i in 0 ..< kindCount:
    pair.press(firstKindControl + i, where & ", button " & $i)
    if pair.original.has(secondPageControl):
      pair.press(secondPageControl, where & ", second page of button " & $i)
  require pair.press(doneControl, where & ", done").isSome

suite "the choice of a team":
  test "is the original's in England":
    let pair = newPair(mainMenu)
    pair.checkKinds("England")
    pair.checkRequests
    pair.compareEverything

  test "is the original's in other countries":
    for first in countup(0, countryCount - 1, mostCountries):
      let pair = newPair(mainMenu, proc (memory: OriginalMemory) =
        for i in 0 ..< countryCount:
          memory.write(playedAt + uint32(i), uint8(i in first ..< first + mostCountries))
        for i in 0 ..< divisionCodeCount:
          memory.write(divisionCodesAt + uint32(i), uint8(i mod divisionCount)))
      pair.checkKinds("countries from " & $first)
      pair.close

  test "is the original's for managers on holiday and of national teams":
    let onHoliday = newPair(mainMenu, proc (memory: OriginalMemory) = memory.write(holidayAt, 1'u8))
    onHoliday.checkRequests
    onHoliday.close
    let leading = newPair(mainMenu, proc (memory: OriginalMemory) =
      let manager = memory.read(clubsAt + uint32(arsenal * clubSize + managerAt), int16)
      memory.write(clubsAt + uint32(england * clubSize + managerAt), manager))
    leading.checkKinds("leading England")
    leading.followRequest(humanTeamsKind, nothing, nothing)
    leading.close

  test "is shown again after going on from a snapshot":
    let player = restore(mainMenu)
    player.press(squadControl)
    let path = newFolder() & "/snapshot"
    player.computer.saveSnapshot(player.original.program, path)
    let other = newPlayer()
    other.computer.restoreSnapshot(path)
    other.wait
    let pair = Pair(original: player, port: other)
    pair.comparePages("after going on")
    for either in [player, other]: either.press(0)
    pair.comparePages("the squad after going on")
