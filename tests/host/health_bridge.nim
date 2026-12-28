## A day in the life of all players, in the place of the original's routine.
##
## A person can take as long as they want to read a page. See `day_pause` for what happens if the
## game is saved meanwhile.

import std/options
import mode/player_days
import original_saves/[addresses, original_memory]
import sim/squads
import ui/report_texts
import computer, day_pause, fixture_list, health_help, live_game, live_moves, live_people,
    live_permits, national_squads_bridge, page_display, processor, stand_ins

const
  passDaysAt* = 0x62984'u32
  isAskingAt = 0xA4495D'u32.listed
    ## While somebody asks to leave, no page may tell who wants him or what he complains about.
  cupBarsAt = 0x8D ## of a player: whether each competition lets him play
  cupKindAt = 0x1C ## of a competition
  (europeanKind, tooLateForGroups) = (2, 3)
  competitionCount = 50

type LiveDays = ref object of PlayerDays
  ## The players of the game in progress. They are only brought up to date for each day.
  live: LiveMarket ## for those who change clubs
  associations: LiveAssociations ## for those who are with their countries
  matches: Matches

template records(days: LiveDays): LivePeople = LivePeople(days.people)
  ## Everybody, with where the original has them.

template memory(days: LiveDays): OriginalMemory = days.records.memory

template market(days: LiveDays): untyped = days.people.market

proc refresh(days: LiveDays) =
  ## See what others have changed. Some teams have players who are made up for a while.
  days.records.refresh
  for club in days.market.game.clubs.ids:
    for id in days.market.club(club).squadPlayers:
      if int(id) >= days.memory.countPlayers: days.memory.addMadeUpPlayer(days.market.game, id)

method store(days: LiveDays; player: PlayerId; outcome: Outcome) =
  ## Let the original know.
  let records = days.records
  records.store(player)
  for other in outcome.affected: records.store(other)
  if outcome.manager.isSome: records.store(outcome.manager.get)
  if outcome.nation.isSome: records.store(outcome.nation.get)
  records.storeRandom

proc openHelp(days: LiveDays): HealthHelp =
  template askOriginal(answer: untyped): untyped =
    {.cast(noSideEffect).}: answer # the rules see only the answer
  let computer = days.records.computer
  result.others = days.records.others
  result.countDaysToMatch = proc (team: ClubId): Option[int] =
    askOriginal(days.matches.countDays(computer, team, days.market.today))
  result.countDaysToSeason = proc (club: ClubId): Option[int] =
    askOriginal(computer.countDaysToSeason(club, days.market.today))
  let permits = computer.memory.newPermits
  result.isAwayWithCountry = proc (player: PlayerId): bool =
    askOriginal(permits.isAwayWithCountry(player))
  result.findDuty = proc (nation: ClubId): Option[Duty] =
    askOriginal(days.associations.findDuty(nation))

method letIn(days: LiveDays) =
  let memory = days.memory
  for number in 0 ..< competitionCount:
    let kindAt = competitionTable.start.listed + Address(number * competitionTable.size + cupKindAt)
    if int(memory.read(kindAt, uint8)) != europeanKind: continue
    for id in 0 ..< memory.countPlayers:
      let place = playerTable.start.listed + Address(id * playerTable.size + cupBarsAt + number)
      if int(memory.read(place, uint8)) == tooLateForGroups: memory.write(place, 0'u8)

method release(days: LiveDays; player: PlayerId) =
  days.live.release(player)
  days.refresh

method endLoan(days: LiveDays; player: PlayerId) =
  days.live.endLoan(player)
  days.refresh

method moveToReserves(days: LiveDays; player: PlayerId) =
  days.live.moveToReserves(player)
  days.refresh

proc show(days: LiveDays; pause: DayPause): bool =
  ## Show a page, and remember meanwhile how the day goes on after it.
  let (computer, memory) = (days.records.computer, days.memory)
  memory.note(pause)
  result = false
  if pause.isQuestion:
    memory.write(isAskingAt, 1'u8)
    result = computer.askAbout(pause.place.player, pause.page)
    memory.write(isAskingAt, 0'u8)
  else: computer.showMessage(pause.page)
  memory.forgetPause
  days.refresh

method tell(days: LiveDays; place: DayPlace; report: Report; aftermath: Aftermath): bool =
  days.records.readNames(place.player)
  days.show(DayPause(place: place, page: days.market.game.write(report),
                     isQuestion: report.isQuestion, aftermath: aftermath))

proc resume(days: LiveDays; pause: DayPause) =
  ## Go on where the day stood when the game was saved.
  let isAllowed = days.show(pause)
  let player = pause.place.player
  if pause.isQuestion:
    days.settleAnswer(pause.place, days.market.player(player).club.get, isAllowed)
  else: days.settle(player, pause.aftermath)
  var next = pause.place
  if next.step < DayStep.high: inc next.step
  else: next = DayPlace(player: PlayerId(int(player) + 1))
  days.goOn(next)

proc begin(days: LiveDays) =
  ## Start the day of the first player, or go on where it stood.
  days.refresh
  days.matches.forget
  days.help = days.openHelp
  let pause = days.memory.readPause
  if pause.isSome: days.resume(pause.get) else: days.passDay
  days.records.storeRandom

proc passDays*(live: LiveMarket; associations: LiveAssociations; forgetsPrime: bool) =
  ## Take over from now on.
  let computer = live.computer
  let days = LiveDays(people: computer.newLivePeople, live: live, associations: associations,
                      matches: Matches(), forgetsPrime: forgetsPrime)
  computer.standInFor(passDaysAt, proc (computer: Computer; registers: Registers) =
    days.begin)
