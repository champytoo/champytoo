## The computer's choice of a team, in the place of the original's.

import std/options
import io/records
import original_saves/fixture_reader
import sim/games
import sim/matches/matches
import sim/teams/selection
import computer, live_game, live_random, partial_game, processor, stand_ins

const chooseTeamAt* = 0x704A0'u32

func readOrder(registers: Registers): Order =
  ## What the original asks for: `eax` is the club, which is at home if `edx` is 0; `ebx` says
  ## whether the match is on, and `ecx` what the team wants.
  func low(register: Register): uint8 = uint8(registers[register] and 0xFF)
  Order(club: ClubId(registers[eax] and 0xFFFF), side: (if low(edx) == 0: homeSide else: awaySide),
        isDuringMatch: low(ebx) != 0, wish: low(ecx).meaning(Wish))

proc chooseTeams*(computer: Computer) =
  ## Take over the choice of teams from now on.
  let partial = computer.memory.newPartialGame
  computer.standInFor(chooseTeamAt, proc (computer: Computer; registers: Registers) =
    let order = registers.readOrder
    let match = computer.memory.readMatch
    partial.refreshFacts
    partial.refreshTeam(order.club)
    if match.competition.isSome: partial.refresh(match.competition.get)
    var random = computer.memory.readRandom
    computer.memory.writeClub(order.club, partial.game.chooseTeam(match, order, random,
                                                               strangersAtHome = true))
    computer.memory.writeRandom(random))
