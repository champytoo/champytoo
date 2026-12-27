## The domestic cups by the port's rules, in the place of the original's routines.

import ../mode/[competition_office, cups, playoffs, super_cups]
import ../sim/[british_cups, continental_cups, cup_plans, playoffs, super_cups]
import ../ui/display
import computer, original_competition_office, processor, stand_ins

const cupRoutines* = { ## where the original has each
  0x9F71C'u32: faCupPlan, 0xA5E84'u32: scottishCupPlan, 0xA6824'u32: scottishLeagueCupPlan,
  0xA71D0'u32: scottishChallengeCupPlan,
  0xAA61C'u32: germanCupPlan, 0xA9D34'u32: germanLeagueCupPlan, 0xAC854'u32: italianCupPlan,
  0xAFDF4'u32: frenchCupPlan, 0xB0664'u32: frenchLeagueCupPlan, 0xB2BF0'u32: spanishCupPlan,
  0xB78F0'u32: belgianCupPlan, 0xBA9DC'u32: portugueseCupPlan}

const
  leagueCupAt* = 0xA04CC'u32
  superCupRoutines* = {
    0xA23FC'u32: charityShield, 0xAF7CC'u32: italianSuperCup, 0xB25A0'u32: spanishSuperCup,
    0xB57E8'u32: dutchSuperCup, 0xB8038'u32: belgianSuperCup, 0xBA33C'u32: portugueseOther}

  playoffRoutines* = {0xA2680'u32: englishPlayoffPlan, 0xA76EC'u32: scottishPlayoffPlan}
  deciderRoutines* = {0xAD0D4'u32: deciderPlans[0], 0xAD450'u32: deciderPlans[1],
                      0xBC3D4'u32: deciderPlans[2]}

proc playCups*(computer: Computer; display: Display) =
  ## Take over from now on.
  let office = computer.newCompetitionOffice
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
  for (address, plan) in cupRoutines: computer.standInFor(address, run(plan))
  for (address, cup) in superCupRoutines: computer.standInFor(address, hold(cup))
  for (address, plan) in playoffRoutines: computer.standInFor(address, playOff(plan))
  for (address, plan) in deciderRoutines: computer.standInFor(address, decide(plan))
  computer.standInFor(leagueCupAt, proc (computer: Computer; registers: Registers): int32 =
    office.begin
    office.playLeagueCup(display))
