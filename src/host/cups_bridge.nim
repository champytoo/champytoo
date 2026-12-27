## The cups for clubs by the port's rules, in the place of the original's routines.

import ../mode/[competition_office, cups, european_cups, playoffs, super_cups]
import ../sim/[british_cups, continental_cups, cup_plans, european_cups, group_stages, playoffs, super_cups]
import ../ui/display
import computer, fixes, original_competition_office, processor, stand_ins

const cupRoutines* = { ## where the original has each
  0x9F71C'u32: faCupPlan, 0xA5E84'u32: scottishCupPlan, 0xA6824'u32: scottishLeagueCupPlan,
  0xA71D0'u32: scottishChallengeCupPlan,
  0xAA61C'u32: germanCupPlan, 0xA9D34'u32: germanLeagueCupPlan, 0xAC854'u32: italianCupPlan,
  0xAFDF4'u32: frenchCupPlan, 0xB0664'u32: frenchLeagueCupPlan, 0xB2BF0'u32: spanishCupPlan,
  0xB78F0'u32: belgianCupPlan, 0xBA9DC'u32: portugueseCupPlan,
  0xA14A0'u32: windscreenShieldPlan, 0xB4E60'u32: dutchCupPlan}

const
  leagueCupAt* = 0xA04CC'u32
  superCupRoutines* = {
    0xA23FC'u32: charityShield, 0xAF7CC'u32: italianSuperCup, 0xB25A0'u32: spanishSuperCup,
    0xB57E8'u32: dutchSuperCup, 0xB8038'u32: belgianSuperCup, 0xBA33C'u32: portugueseOther}

  playoffRoutines* = {0xA2680'u32: englishPlayoffPlan, 0xA76EC'u32: scottishPlayoffPlan}
  deciderRoutines* = {0xAD0D4'u32: deciderPlans[0], 0xAD450'u32: deciderPlans[1],
                      0xBC3D4'u32: deciderPlans[2]}
  groupPlayoffRoutines* = {0xB6CB4'u32: dutchPlayoffPlan, 0xB9790'u32: belgianPlayoffPlan}

  europeanCupRoutines* = {0x99BEC'u32: championsLeaguePlan, 0x9C01C'u32: cupWinnersCupPlan,
                          0x9D94C'u32: uefaCupPlan}
  worldClubCupAt* = 0x9EA68'u32
  europeanSuperCupAt* = 0x9EE6C'u32

proc playCups*(computer: Computer; display: Display; keptBugs: set[Bug]) =
  ## Take over from now on.
  let office = computer.newCompetitionOffice
  office.letsBannedHolderPlay = bannedHolderPlays in keptBugs
  proc run(plan: CupPlan): StandIn =
    result = proc (computer: Computer; registers: Registers): int32 =
      office.begin
      office.playCup(display, plan)
  proc hold(cup: FamousCompetition): StandIn =
    result = proc (computer: Computer; registers: Registers): int32 =
      office.begin
      if office.game.today.get.isOn(seasonStart):
        office.holdSuperCup(display, cup.superCupFor(office.game.season))
  proc playOff(plan: PlayoffPlan): StandIn =
    result = proc (computer: Computer; registers: Registers): int32 =
      office.begin
      office.holdPlayoffs(display, plan)
  proc decide(plan: DeciderPlan): StandIn =
    result = proc (computer: Computer; registers: Registers): int32 =
      office.begin
      office.holdDecider(display, plan)
  proc playInGroups(plan: GroupPlayoffPlan): StandIn =
    result = proc (computer: Computer; registers: Registers): int32 =
      office.begin
      office.holdGroupPlayoffs(display, plan)
  proc playEuropean(cup: EuropeanCup): StandIn =
    result = proc (computer: Computer; registers: Registers): int32 =
      office.begin
      office.playEuropeanCup(display, cup)
  for (address, cup) in europeanCupRoutines: computer.standInFor(address, playEuropean(cup))
  computer.standInFor(worldClubCupAt, proc (computer: Computer; registers: Registers): int32 =
    office.begin
    office.holdWorldClubCup(display))
  computer.standInFor(europeanSuperCupAt, proc (computer: Computer; registers: Registers): int32 =
    office.begin
    office.holdEuropeanSuperCup(display))
  for (address, plan) in groupPlayoffRoutines: computer.standInFor(address, playInGroups(plan))
  for (address, plan) in cupRoutines: computer.standInFor(address, run(plan))
  for (address, cup) in superCupRoutines: computer.standInFor(address, hold(cup))
  for (address, plan) in playoffRoutines: computer.standInFor(address, playOff(plan))
  for (address, plan) in deciderRoutines: computer.standInFor(address, decide(plan))
  computer.standInFor(leagueCupAt, proc (computer: Computer; registers: Registers): int32 =
    office.begin
    office.playLeagueCup(display))
