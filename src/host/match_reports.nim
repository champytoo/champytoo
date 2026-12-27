## A match as its report tells of it, out of the original's memory.

import std/options
import ../io/texts
import ../sim/[games, matches]
import ../ui/round_names
import computer, guest_memory, live_game, live_match, live_names

func readName(memory: GuestMemory; number: int32): string =
  ## A name by its number, of which only the lower half counts.
  let number = int(number) and 0xFFFF
  if number < int(memory.read(nameCount, uint32)): memory.readText(memory.readNameText(number))
  else: ""

func isSame(memory: GuestMemory; player: PlayerId; first, second: string): bool =
  ## Is it still the player with these names? His record may belong to somebody else by now.
  let (firstAt, secondAt) = memory.nameAddresses(player)
  memory.readText(firstAt) == first and memory.readText(secondAt) == second

func readReportedName(memory: GuestMemory; side: MatchSide; shirt: int;
                      wearer: Option[PlayerId]): ReportedName =
  let (firstNumber, familyNumber) = memory.readNameNumbers(side, shirt)
  let (first, second) = (memory.readName(firstNumber), memory.readName(familyNumber))
  result = ReportedName(firstName: first.decode, secondName: second.decode)
  if wearer.isSome and memory.isSame(wearer.get, first, second): result.player = wearer

func nameOccasion(memory: GuestMemory; match: Match): string =
  ## The competition and the round of a match, in short.
  let id = match.competition.get
  var game: Game
  game.competitions.items.setLen(int(id) + 1)
  game.competitions[id] = memory.readCompetition(id)
  game.nameRound(id, match.round, shortForm)

proc readReport*(computer: Computer): MatchReport =
  ## The match that is remembered now.
  result.match = computer.memory.readMatch
  for side, team in result.match.teams:
    for shirt, appearance in team.appearances:
      if appearance.wearer.isSome:
        result.names[side][shirt] =
          computer.memory.readReportedName(side, shirt, appearance.wearer)
  result.occasion = computer.memory.nameOccasion(result.match)
