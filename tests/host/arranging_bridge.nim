## Arranging matches by the port's rules, in the place of the original's routines.

import std/options
import io/texts
import mode/[arranging, fixture_office, news]
import original_saves/[addresses, game_reader, original_memory]
import sim/[fixtures, games, grounds]
import ui/display
import ui/match_news
import computer, date_arguments, live_fixtures, live_grounds, original_fixture_office, processor,
    stand_ins

const
  arrangeAt* = 0x411B8'u32
  tellDrawAt* = 0x433DC'u32
  clearCalendarAt* = 0x3FF2C'u32
  chooseHostGroundsAt* = 0x40410'u32
  firstYear = 1900
  namedGround = 0x18BB78'u32.listed ## a text, empty if there is none
  findByName = 0x1B970'u32
  (clubNames, nationalNames) = (1, 2) ## the kinds of names to look for
  nobodyAt = 0xA3AF40'u32.listed ## what the search for a club returns if there is none

proc takeNamedGround(computer: Computer): Option[ClubId] =
  ## The ground that somebody has named for the next match, by a club or a country.
  let memory = computer.memory
  if memory.read(namedGround, uint8) == 0: return
  proc find(kind: int): int =
    let found = computer.call(findByName, {eax: int(namedGround), edx: kind})
    int(cast[int16](found and 0xFFFF))
  var id = find(clubNames)
  if id == int(memory.read(nobodyAt, int16)) or memory.readClub(ClubId(id)).isUnder21:
    id = find(nationalNames)
  if id < 0:
    raise newException(ValueError, "there is no ground of " & memory.readText(namedGround))
  memory.write(namedGround, 0'u8)
  some(ClubId(id))

func readArrangement(memory: OriginalMemory; registers: Registers): Arrangement =
  ## The registers have the day, the month and the year, then the day of the limit; the rest is on
  ## the stack.
  func argument(number: int): uint32 =
    memory.read(registers[esp] + uint32(4 * number), uint32)
  func small(number: uint32): int = int(cast[int8](number and 0xFF))
  func club(number: uint32): ClubId = ClubId(cast[int16](number and 0xFFFF))
  result = Arrangement(
    proposal: Proposal(competition: CompetitionId(small(argument(2))), round: small(argument(3)),
                       teams: [club(argument(4)), club(argument(5))]),
    start: Date(day: small(registers[eax]), month: small(registers[edx]),
                year: firstYear + int(registers[ebx] and 0xFF)),
    direction: (if small(argument(6)) > 0: forward else: backward),
    reason: memory.readText(argument(7)).decode)
  let limitDay = small(registers[ecx])
  if limitDay != 0:
    result.limit = some(Date(day: limitDay, month: small(argument(1)), year: result.start.year))

func readDrawn(memory: OriginalMemory; registers: Registers): DrawnTeams =
  ## Up to two teams for each side.
  func toTeam(number: int): Option[ClubId] =
    if number < 0: none(ClubId) else: some(ClubId(number))
  [homeSide: [registers.readShort(edx).toTeam, registers.readShort(ebx).toTeam],
   awaySide: [registers.readShort(ecx).toTeam, memory.readArgument(registers, 1).toTeam]]

proc chooseHostGrounds*(computer: Computer) =
  ## Choose where a great competition of countries is played. The original ends the program if one
  ## of the clubs in France that it names for 1998 is missing.
  computer.standInFor(chooseHostGroundsAt,
                      proc (computer: Computer; registers: Registers) =
    let memory = computer.memory
    let id = CompetitionId(registers[eax] and 0xFF)
    memory.writeHostGrounds(memory.readGame.chooseHostGrounds(id)))

proc arrangeMatches*(computer: Computer; display: Display) =
  ## Take over from now on.
  let office = computer.newFixtureOffice
  computer.standInFor(arrangeAt, stackArguments = 7,
                      standIn = proc (computer: Computer; registers: Registers) =
    office.lookAgain
    var wish = computer.memory.readArrangement(registers)
    wish.ground = computer.takeNamedGround
    office.arrange(display, wish))
  computer.standInFor(tellDrawAt, stackArguments = 1,
                      standIn = proc (computer: Computer; registers: Registers) =
    let competition = CompetitionId(registers[eax] and 0xFF)
    let drawn = computer.memory.readDrawn(registers)
    office.lookAgain
    for side in drawn:
      for team in side:
        if team.isSome: office.refresh([team.get])
    display.tell(office, competition, office.game.tellAboutDraw(competition, drawn)))
  computer.standInFor(clearCalendarAt, proc (computer: Computer; registers: Registers) =
    computer.memory.clearCalendar)
  computer.chooseHostGrounds
