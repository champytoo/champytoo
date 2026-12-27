## The domestic cups by the port's rules, in the place of the original's routines.

import ../mode/[competition_office, cups]
import ../sim/[british_cups, continental_cups, cup_plans]
import ../ui/display
import computer, original_competition_office, processor, stand_ins

const cupRoutines* = { ## where the original has each
  0x9F71C'u32: faCupPlan, 0xA5E84'u32: scottishCupPlan, 0xA6824'u32: scottishLeagueCupPlan,
  0xAA61C'u32: germanCupPlan, 0xAC854'u32: italianCupPlan, 0xAFDF4'u32: frenchCupPlan,
  0xB0664'u32: frenchLeagueCupPlan, 0xB2BF0'u32: spanishCupPlan, 0xB78F0'u32: belgianCupPlan,
  0xBA9DC'u32: portugueseCupPlan}

proc playCups*(computer: Computer; display: Display) =
  ## Take over from now on.
  let office = computer.newCompetitionOffice
  proc run(plan: CupPlan): StandIn =
    result = proc (computer: Computer; registers: Registers): int32 =
      office.begin
      office.playCup(display, plan)
  for (address, plan) in cupRoutines: computer.standInFor(address, run(plan))
