## What boards tell the people who play, for the parts of the original that know when.

import std/options
import io/texts
import original_saves/[addresses, original_memory]
import sim/[games, teams]
import sim/clubs/club_years
import ui/[board_comments, display, season_news, table_news]
import boards_bridge, computer, partial_game, processor, stand_ins

const
  resultAt* = 0x528D8'u32
  eventAt* = 0x52810'u32
  positionAt* = 0x5271C'u32
  giftAt* = 0x525E0'u32
  newSeatsAt* = 0x526A8'u32
  retirementAt* = 0x529A0'u32

proc comment(boards: Boards; display: Display; message: Option[Message]) =
  ## Only people read what a board says.
  if message.isNone or not boards.game.isLedByHuman(message.get.team): return
  boards.partial.refreshWithNames(message.get.team)
  display.tell(message.get)

func readStack[T](computer: Computer; registers: Registers; number: int; kind: typedesc[T]): T =
  ## An argument, by the number of its first four bytes.
  computer.memory.read(registers[esp] + 4 * uint32(number + 1), T)

proc commentForBoards*(computer: Computer; display: Display; boards: Boards) =
  ## Take over all of these.
  proc takeOver(listing: Address; describe: proc (team: ClubId;
                  registers: Registers): Option[Message] {.gcsafe.}; stackArguments = 0) =
    computer.standInFor(listing, stackArguments = stackArguments,
                        standIn = proc (computer: Computer; registers: Registers) =
      let team = ClubId(registers.readShort(eax))
      boards.partial.refreshFacts
      boards.refreshTeam(team)
      boards.comment(display, describe(team, registers)))
  proc readWords(registers: Registers): string = computer.memory.readText(registers[ebx]).decode
  takeOver(resultAt, proc (team: ClubId; registers: Registers): Option[Message] =
    boards.game.commentOnResult(team, registers.readShort(edx), registers.readWords))
  takeOver(eventAt, proc (team: ClubId; registers: Registers): Option[Message] =
    boards.game.commentOnEvent(team, registers.readShort(edx), registers.readWords))
  takeOver(positionAt, proc (team: ClubId; registers: Registers): Option[Message] =
    let words = registers.readShort(edx).describePosition
    if words.isSome: some(Message(team: team, title: boards.game.titleOfVerdict(team),
        text: words.get))
    else: none(Message))
  takeOver(giftAt, stackArguments = 2, describe = proc (team: ClubId;
      registers: Registers): Option[Message] =
    some(boards.game.clubs[team].describeGift(team, computer.readStack(registers, 0, float64))))
  takeOver(newSeatsAt, stackArguments = 4, describe = proc (team: ClubId;
      registers: Registers): Option[Message] =
    var club = boards.game.clubs[team]
    club.capacity = computer.readStack(registers, 3, int32)
    some(club.describeGrowth(team, Growth(cost: computer.readStack(registers, 0, float64),
                                          seats: computer.readStack(registers, 2, int32)))))
  computer.standInFor(retirementAt, proc (computer: Computer; registers: Registers) =
    let team = ClubId(registers.readShort(eax))
    boards.partial.refreshFacts
    boards.refreshTeam(team)
    boards.partial.refreshWithNames(team)
    boards.partial.refreshWithNames(boards.game.clubs[team].manager.get)
    display.tell(boards.game.tellRetirement(team)))
