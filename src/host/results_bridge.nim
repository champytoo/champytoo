## What follows from a match, by the port in the place of the original's routine for it.

import std/options
import ../mode/[competition_office, match_results]
import ../original_saves/[guest_memory, layout, live_fixtures, live_game, live_match, live_random,
                          live_tables]
import ../sim/[games, matches, prizes, results]
import ../ui/display
import computer, original_competition_office, processor, stand_ins

const
  settleAt* = 0x2401C'u32
  payAt* = 0x33E6C'u32
  payStack = 7 ## how many arguments of four bytes it gets there

func placesOf(memory: GuestMemory; team: ClubId): seq[MemoryPlace] =
  ## A team, its manager and its players.
  result.add team.placeOf
  let club = memory.readClub(team)
  if club.manager.isSome: result.add club.manager.get.placeOf
  for member in club.squad:
    if member.isSome: result.add member.get.placeOf

func placesOf(memory: GuestMemory; game: Game; match: Match): seq[MemoryPlace] =
  ## Where the result of a match can change something.
  let id = match.competition.get
  result = @[randomPlace, id.placeOf, game.famous[uefaCup].placeOf]
  for team in match.teams: result.add memory.placesOf(team.club.get)
  case game.findConsequence(match)
  of countsInTable: result.add memory.placeOfTables(id)
  of needsReplay: result.add calendarPlaces
  of staysOpen, winsPlayoff, winsTie, winsCup: discard

func readPrize(memory: GuestMemory; registers: Registers): Prize =
  func number(place: int): int = int(memory.read(registers[esp] + uint32(4 * place), int8))
  let (amount, competition) = (memory.read(registers[esp] + 4, float64), CompetitionId(number(4)))
  let reason = PrizeReason(number(3))
  case reason
  of reachedRound:
    Prize(amount: amount, competition: competition, reason: reason, round: number(5))
  of wonPoints:
    Prize(amount: amount, competition: competition, reason: reason, points: number(6),
          matchRound: number(5))
  of finishedAt:
    Prize(amount: amount, competition: competition, reason: reason, place: number(7))
  of sharedTitle, wonTitle: Prize(amount: amount, competition: competition, reason: reason)

proc settleMatches*(computer: Computer; display: Display) =
  ## Take over from now on.
  let office = computer.newCompetitionOffice
  computer.standInFor(settleAt, proc (computer: Computer; registers: Registers): int32 =
    let match = computer.memory.readMatch
    office.begin
    computer.remember(computer.memory.placesOf(office.game, match))
    office.settle(display, match))
  computer.standInFor(payAt, stackArguments = payStack,
                      standIn = proc (computer: Computer; registers: Registers): int32 =
    office.begin
    office.pay(display, ClubId(registers.readShort(eax)), computer.memory.readPrize(registers)))
