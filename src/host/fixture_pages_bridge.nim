## The pages of matches that are still to come or over, in the place of the original's.

import std/[options, sets]
import ../mode/[day_fixtures, day_results, fixture_office, team_fixtures]
import ../ui/[display, match_rules]
import computer, date_arguments, original_fixture_office, processor, stand_ins

const
  dayPageAt* = 0x3CF30'u32
  teamPageAt* = 0x3E224'u32
  resultsAt* = 0x44414'u32
  nextMatchesAt* = 0x43874'u32
  rulesAt* = 0x43A68'u32

func toChoice[T](number: int; kind: typedesc[T]): Option[T] =
  if number < 0: none(T) else: some(T(number))

func readWish(computer: Computer; registers: Registers): DayWish =
  DayWish(date: registers.readDate, team: registers.readShort(ecx).toChoice(ClubId),
          competition: computer.memory.readArgument(registers, 1).toChoice(CompetitionId),
          canChangeDate: computer.memory.readArgument(registers, 2) != 0)

proc showFixtures*(computer: Computer; display: Display) =
  ## Take over from now on.
  let office = computer.newFixtureOffice
  computer.standInFor(dayPageAt, stackArguments = 2,
                      standIn = proc (computer: Computer; registers: Registers): int32 =
    var seen: HashSet[ClubId]
    office.lookAgain
    office.showDay(display, computer.readWish(registers), seen))
  computer.standInFor(teamPageAt, proc (computer: Computer; registers: Registers): int32 =
    office.showTeamFixtures(display, ClubId(registers.readShort(eax))))
  computer.standInFor(resultsAt, proc (computer: Computer; registers: Registers): int32 =
    office.lookAgain
    office.showResults(display))
  computer.standInFor(nextMatchesAt, proc (computer: Computer; registers: Registers): int32 =
    office.lookAgain
    office.tellNextMatches(display))
  computer.standInFor(rulesAt, proc (computer: Computer; registers: Registers): int32 =
    let competition = CompetitionId(registers[eax] and 0xFF)
    office.lookAgain
    let text = office.game.describeRules(competition, int(registers[edx] and 0xFF))
    display.tell(Message(competition: some(competition), title: "Match Rules", text: text)))
