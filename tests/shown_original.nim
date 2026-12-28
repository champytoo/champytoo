## What the port's display has to know of the game, from the original's memory. Pages that a click
## on a name opens are not opened here: for tests the host's display has done that already.

import std/options
import app/shown_game
import host/[computer, processor]
import original_saves/[addresses, fact_reader, original_memory]
import sim/games

type ShownOriginal* = ref object of ShownGame
  computer*: Computer

const
  countLedTeams = 0x7A258'u32
  settingUpAt = 0xA44965'u32.listed
  isMenuOpenAt* = 0xA44966'u32.listed

method today(shown: ShownOriginal): Option[Date] =
  var game: Game
  shown.computer.memory.readFacts(game)
  game.today

method isUnattended(shown: ShownOriginal): bool =
  let memory = shown.computer.memory
  memory.read(settingUpAt, uint8) == 0 and memory.read(isMenuOpenAt, uint8) == 0 and
    (shown.computer.call(countLedTeams, {eax: -1, edx: -1, ebx: 0}) and 0xFFFF) == 0

method openClub(shown: ShownOriginal; club: ClubId): bool = true
