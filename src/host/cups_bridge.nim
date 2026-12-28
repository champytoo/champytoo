## The cups for clubs by the port's rules, in the place of the original's routines.

import ../mode/[competition_office, cups, european_cups, national_matches,
    national_playoffs, playoffs, qualifiers, super_cups, tournaments]
import ../original_saves/layout
import ../sim/[british_cups, continental_cups, cup_plans, european_cups, group_stages, playoffs,
    super_cups, tournaments]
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
  qualifierRoutines* = {0x95E2C'u32: worldCupQualifierPlan, 0x98140'u32: europeanQualifierPlan}
  tournamentRoutines* = {0x94294'u32: worldCupPlan, 0x973E0'u32: europeanChampionshipPlan}
  worldCupPlayoffsAt* = 0x958E8'u32
  nationalFriendliesAt* = 0x98D34'u32
  worldClubCupAt* = 0x9EA68'u32
  europeanSuperCupAt* = 0x9EE6C'u32

type
  Takeover = object
    computer: Computer
    office: CompetitionOffice
    display: Display
  Play[Plan] = proc (office: CompetitionOffice; display: Display; plan: Plan) {.nimcall, gcsafe.}
    ## What a competition does every day.

proc take[Plan](takeover: Takeover; address: Address; plan: Plan; play: Play[Plan]) =
  ## Play a competition by the port's rules from now on.
  let (office, display) = (takeover.office, takeover.display)
  takeover.computer.standInFor(address, proc (computer: Computer; registers: Registers): int32 =
    office.begin
    play(office, display, plan))

proc takeAll[Plan](takeover: Takeover; routines: openArray[(Address, Plan)]; play: Play[Plan]) =
  for (address, plan) in routines: takeover.take(address, plan, play)

proc take(takeover: Takeover; address: Address;
          play: proc (office: CompetitionOffice; display: Display) {.nimcall, gcsafe.}) =
  ## The same for one that has rules of its own.
  takeover.take(address, play, proc (office: CompetitionOffice; display: Display;
                                     plan: typeof(play)) = plan(office, display))

proc holdWhenDue(office: CompetitionOffice; display: Display; cup: FamousCompetition) =
  if office.game.today.get.isOn(seasonStart):
    office.holdSuperCup(display, cup.superCupFor(office.game.season))

proc playCups*(computer: Computer; display: Display; keptBugs: set[Bug]) =
  ## Take over from now on.
  let takeover = Takeover(computer: computer, office: computer.newCompetitionOffice,
                          display: display)
  takeover.office.letsBannedHolderPlay = bannedHolderPlays in keptBugs
  takeover.office.mixesUpHosts = mixedUpHosts in keptBugs
  takeover.takeAll(qualifierRoutines, playQualifiers)
  takeover.takeAll(tournamentRoutines, playTournament)
  takeover.take(worldCupPlayoffsAt, worldCupPlayoffPlan, holdNationalPlayoffs)
  takeover.take(nationalFriendliesAt, arrangeNationalFriendlies)
  takeover.takeAll(europeanCupRoutines, playEuropeanCup)
  takeover.take(worldClubCupAt, holdWorldClubCup)
  takeover.take(europeanSuperCupAt, holdEuropeanSuperCup)
  takeover.takeAll(cupRoutines, playCup)
  takeover.take(leagueCupAt, playLeagueCup)
  takeover.takeAll(superCupRoutines, holdWhenDue)
  takeover.takeAll(playoffRoutines, holdPlayoffs)
  takeover.takeAll(deciderRoutines, holdDecider)
  takeover.takeAll(groupPlayoffRoutines, holdGroupPlayoffs)
