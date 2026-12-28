## Read the game in progress from the original's memory, and write it back.

import std/[monotimes, options, times]
import host/[computer, live_game]
import original_saves/original_memory
import sim/games
import player, states, suites

suite "the game in progress":
  test "has the players and clubs that it should":
    let player = restore(mainMenu)
    let start = getMonoTime()
    let game = readGame(player.computer.memory)
    echo "    read in ", (getMonoTime() - start).inMilliseconds, " ms"
    check game.today == some(Date(year: 1997, month: 7, day: 16))
    var arsenal: ClubId
    for id, club in game.clubs:
      if club.englishShortName == "Arsenal": arsenal = id
    check game.managers[game.clubs[arsenal].manager.get].secondName == "Porter"
    var names: seq[string]
    for member in game.clubs[arsenal].squad:
      if member.isSome: names.add game.players[member.get].secondName
    check "Bergkamp" in names

  test "is the same in every byte after it was written back":
    let memory = restore(mainMenu).computer.memory
    let before = memory.readBytes(0x1000000, 0xB00000)
    let game = readGame(memory)
    for id, player in game.players: memory.writePlayer(id, player)
    for id, club in game.clubs: memory.writeClub(id, club)
    check memory.readBytes(0x1000000, 0xB00000) == before

  test "remembers what was changed":
    let memory = restore(mainMenu).computer.memory
    var changed = memory.readPlayer(PlayerId(100))
    changed.club = none(ClubId)
    changed.positions[anchor] = 2
    changed.sides[center] = 1
    changed.contractEnds = some(Date(year: 2001, month: 6, day: 30))
    changed.attributes[technique] = 20
    memory.writePlayer(PlayerId(100), changed)
    check memory.readPlayer(PlayerId(100)) == changed
