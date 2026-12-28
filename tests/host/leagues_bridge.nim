## The leagues by the port's rules, in the place of the original's routines.

import mode/[competition_office, league_days, league_ends, league_season, season_outcomes]
import original_saves/addresses
import sim/league_plans
import ui/display
import computer, original_competition_office, processor, stand_ins

type LeagueRoutine = tuple[address: Address, division: FamousCompetition]

const
  leagueRoutines: seq[LeagueRoutine] = @[
    (0xA3188'u32, englishPremier), (0xA3CFC'u32, englishFirst), (0xA4970'u32, englishSecond),
    (0xA55E0'u32, englishThird), (0xA7ED0'u32, scottishPremier), (0xA8654'u32, scottishFirst),
    (0xA8E90'u32, scottishSecond), (0xA9664'u32, scottishThird), (0xAB1A0'u32, germanFirst),
    (0xABC18'u32, germanSecond), (0xADD6C'u32, italianFirst), (0xAED70'u32, italianSecond),
    (0xB1168'u32, frenchFirst), (0xB1B88'u32, frenchSecond), (0xB379C'u32, spanishFirst),
    (0xB412C'u32, spanishSecond), (0xB5EC0'u32, dutchFirst), (0xB66C4'u32, dutchSecond),
    (0xB86B4'u32, belgianFirst), (0xB9110'u32, belgianSecond), (0xBB590'u32, portugueseFirst),
    (0xBBE04'u32, portugueseSecond)]
  orderTablesAt = 0x6A028'u32
  (finishSpainAt, finishNetherlandsAt, finishBelgiumAt) =
    (0xB465C'u32, 0xB7180'u32, 0xB9BD0'u32)
  (winLeagueAt, winPromotionAt, missPromotionAt) = (0x6AEB4'u32, 0x6B53C'u32, 0x6BAA0'u32)
  (comeThroughAt, goOutAt) = (0x6BB7C'u32, 0x6BEC4'u32)
  (playForTitleAt, reachPlayoffsAt, playForPlaceAt) = (0x6C130'u32, 0x6C17C'u32, 0x6C2A0'u32)
  (playToStayAt, relegateAt) = (0x6C2EC'u32, 0x6C334'u32)

func isSeasonStart(game: Game): bool =
  let today = game.today.get
  (today.day, today.month) == (16, 7)

proc runLeagues(computer: Computer; display: Display) =
  ## What each league does every day.
  let office = computer.newCompetitionOffice
  proc run(division: FamousCompetition): StandInWithoutResult =
    result = proc (computer: Computer; registers: Registers) =
      office.begin
      let plan = division.planFor(office.game.season)
      if office.game.isSeasonStart: office.beginLeague(display, plan)
      else: office.settleLeague(display, plan)
  for (address, division) in leagueRoutines: computer.standInFor(address, run(division))
  computer.standInFor(orderTablesAt, proc (computer: Computer; registers: Registers) =
    office.begin
    office.orderTables(display))

proc finishLeagues(computer: Computer; display: Display) =
  ## What some do on the last day of the season.
  let office = computer.newCompetitionOffice
  type Finish = proc (office: CompetitionOffice; display: Display) {.nimcall, gcsafe.}
  proc run(finish: Finish): StandInWithoutResult =
    result = proc (computer: Computer; registers: Registers) =
      office.begin
      office.finish(display)
  computer.standInFor(finishSpainAt, run(finishSpain))
  computer.standInFor(finishNetherlandsAt, run(finishNetherlands))
  computer.standInFor(finishBelgiumAt, run(finishBelgium))

proc settlePlaces(computer: Computer; display: Display) =
  ## What becomes of somebody at a place in a table, for the cups and playoffs of the original.
  let office = computer.newCompetitionOffice
  type Settle = proc (spot: Spot; fate: Fate; places: int) {.gcsafe.}
  proc run(settle: Settle): StandInWithoutResult =
    result = proc (computer: Computer; registers: Registers) =
      office.begin
      let spot = Spot(competition: CompetitionId(registers.readByte(eax)),
                      group: registers.readByte(edx), line: registers.readByte(ebx))
      let table = office.readTable(spot.competition, spot.group)
      settle(spot, table.lines[spot.line].fate, registers.readByte(ecx))
  computer.standInFor(winLeagueAt, run(proc (spot: Spot; fate: Fate; places: int) =
    office.winLeague(display, spot, fate)))
  computer.standInFor(winPromotionAt, run(proc (spot: Spot; fate: Fate; places: int) =
    office.winPromotion(display, spot, fate)))
  computer.standInFor(missPromotionAt, run(proc (spot: Spot; fate: Fate; places: int) =
    office.missPromotion(spot, fate)))
  computer.standInFor(comeThroughAt, run(proc (spot: Spot; fate: Fate; places: int) =
    office.comeThrough(display, spot, fate, places)))
  computer.standInFor(goOutAt, run(proc (spot: Spot; fate: Fate; places: int) =
    office.goOut(display, spot, fate, places)))
  computer.standInFor(reachPlayoffsAt, run(proc (spot: Spot; fate: Fate; places: int) =
    office.reachPlayoffs(display, spot, fate)))
  computer.standInFor(playToStayAt, run(proc (spot: Spot; fate: Fate; places: int) =
    office.keepForPlayoffs(spot, fate, spared = {inPlayoffs, goesDown})))
  for address in [playForTitleAt, playForPlaceAt]:
    computer.standInFor(address, run(proc (spot: Spot; fate: Fate; places: int) =
      office.keepForPlayoffs(spot, fate, spared = {champion, goesUp, inPlayoffs})))
  computer.standInFor(relegateAt, run(proc (spot: Spot; fate: Fate; places: int) =
    office.relegate(display, spot, fate)))

proc playLeagues*(computer: Computer; display: Display) =
  ## Take over from now on.
  computer.runLeagues(display)
  computer.finishLeagues(display)
  computer.settlePlaces(display)
