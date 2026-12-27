## The rules of friendly matches in the place of the original's.

import ../mode/[arranging, fixture_office]
import ../sim/friendlies
import computer, date_arguments, original_fixture_office, processor, stand_ins

const
  canPlayAt* = 0x42488'u32
  wantsAt* = 0x426FC'u32
  arrangeFriendlyAt* = 0x4290C'u32
  yes = 0 ## what the original's two questions return for it

func answer(isYes: bool): int32 = (if isYes: yes else: 1)

proc arrangeFriendlies*(computer: Computer) =
  ## Take over from now on.
  let office = computer.newFixtureOffice
  computer.standInFor(canPlayAt, proc (computer: Computer; registers: Registers): int32 =
    let team = ClubId(registers.readShort(ecx))
    office.lookAgain
    office.refresh([team])
    answer(office.game.canPlayFriendly(team, registers.readDate, office.fixturesOn,
                                       office.leagueDays)))
  computer.standInFor(wantsAt, stackArguments = 2,
                      standIn = proc (computer: Computer; registers: Registers): int32 =
    let team = ClubId(registers.readShort(ecx))
    let opponent = ClubId(computer.memory.readArgument(registers, 1))
    office.lookAgain
    office.refresh([team, opponent])
    answer(office.game.wantsFriendly(
      team, opponent, isAway = computer.memory.readArgument(registers, 2) != 0,
      date = registers.readDate, fixturesOn = office.fixturesOn)))
  computer.standInFor(arrangeFriendlyAt, stackArguments = 1,
                      standIn = proc (computer: Computer; registers: Registers): int32 =
    let teams = [homeSide: ClubId(registers.readShort(ecx)),
                 awaySide: ClubId(computer.memory.readArgument(registers, 1))]
    office.lookAgain
    office.refresh(teams)
    let competition = office.game.findFriendlyCompetition(teams)
    discard office.book(Proposal(competition: competition, teams: teams), registers.readDate))
