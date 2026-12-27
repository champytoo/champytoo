## A day in the life of all players, in the place of the original's routine: health, bans,
## contracts, wishes and loans. The news about it are the port's too, on the original's pages for
## messages.
##
## A person can take as long as they want to read a page. See `day_pause` for what happens if the
## game is saved meanwhile.

import std/options
import ../sim/[development, health_days, market, player_days, reports, squads, wishes]
import ../ui/[display, report_texts]
import computer, day_pause, fixture_list, guest_memory, health_help, layout,
    live_game, live_people, messages, player_questions, processor, stand_ins

const
  passDaysAt* = 0x62984'u32
  (transferAt, releaseAt, endLoanAt) = (0x86FE0'u32, 0x88528'u32, 0x88454'u32)
  toReserves = 4 ## a kind of transfer
  isAskingAt = 0xA4495D'u32.listed
    ## While somebody asks to leave, no page may tell who wants him or what he complains about.
  cupBarsAt = 0x8D ## of a player: whether each competition lets him play
  cupKindAt = 0x1C ## of a competition
  (europeanKind, tooLateForGroups) = (2, 3)
  competitionCount = 50
  europeanSpring = (month: 1, day: 15) ## when those who came too late for the groups may play
  noTextAt = 0xE9F80'u32.listed

type LiveDays = ref object
  ## The players of the game in progress. They are only brought up to date for each day.
  people: LivePeople
  matches: Matches
  help: HealthHelp
  forgetsPrime: bool ## when it is judged how good somebody is

template memory(days: LiveDays): GuestMemory = days.people.memory

template market(days: LiveDays): untyped = days.people.market

template random(days: LiveDays): untyped = days.people.random

proc refresh(days: LiveDays) =
  ## See what others have changed. Some teams have players who are made up for a while.
  days.people.refresh
  for club in days.market.game.clubs.ids:
    for id in days.market.club(club).squadPlayers:
      if int(id) >= days.memory.countPlayers: days.memory.addMadeUpPlayer(days.market.game, id)

proc storeAll(days: LiveDays; id: PlayerId; outcome = Outcome()) =
  ## Let the original know all that has changed since the player before.
  days.people.store(id)
  for other in outcome.affected: days.people.store(other)
  if outcome.manager.isSome: days.people.store(outcome.manager.get)
  days.people.storeRandom

proc openHelp(days: LiveDays): HealthHelp =
  template askOriginal(answer: untyped): untyped =
    {.cast(noSideEffect).}: answer # the rules see only the answer
  let computer = days.people.computer
  result.others = days.people.others
  result.countDaysToMatch = proc (team: ClubId): Option[int] =
    askOriginal(days.matches.countDays(computer, team, days.market.today))
  result.countDaysToSeason = proc (club: ClubId): Option[int] =
    askOriginal(computer.countDaysToSeason(club, days.market.today))
  result.isAwayWithCountry = proc (player: PlayerId): bool =
    askOriginal(computer.isAwayWithCountry(player))
  result.findDuty = proc (nation: ClubId): Option[Duty] = askOriginal(computer.findDuty(nation))
  result.withdraw = proc (market: var Market; id: PlayerId; takesShirt: bool) =
    askOriginal:
      days.people.store(id)
      computer.sendHome(id, market.player(id).nation.get, takesShirt)
      days.people.refresh(market)

proc letIn(days: LiveDays) =
  ## Let all play in Europe whom their clubs had signed too late for the groups.
  let memory = days.memory
  for number in 0 ..< competitionCount:
    let kindAt = competitionTable.start.listed + Address(number * competitionTable.size + cupKindAt)
    if int(memory.read(kindAt, uint8)) != europeanKind: continue
    for id in 0 ..< memory.countPlayers:
      let place = playerTable.start.listed + Address(id * playerTable.size + cupBarsAt + number)
      if int(memory.read(place, uint8)) == tooLateForGroups: memory.write(place, 0'u8)

proc follow(days: LiveDays; id: PlayerId; aftermath: Aftermath) =
  ## Do what comes after a report. The transfer market does some of it.
  let club = days.market.player(id).club.get
  case aftermath
  of nothingFollows: return
  of accepts, refuses:
    days.market.takeAnswer(id, aftermath == accepts, days.random)
    return
  of isReleased:
    let nowhere = days.market.game.freeTransfer.get
    days.people.computer.call(releaseAt, {eax: int(id), edx: int(nowhere)})
  of returnsFromLoan: days.people.computer.call(endLoanAt, {eax: int(id)})
  of joinsReserves:
    const nothing = 0
    let reserves = days.market.club(club).reserves.get
    days.people.computer.call(transferAt, {eax: int(id), edx: int(reserves), ebx: toReserves},
                       nothing, nothing, nothing, nothing, nothing, nothing, int(noTextAt))
  days.refresh

proc tell(days: LiveDays; place: DayPlace; page: Message; isQuestion: bool;
          aftermath: Aftermath): bool =
  ## Show a page. Returns the answer, if it is a question.
  let (computer, memory) = (days.people.computer, days.memory)
  memory.note(DayPause(place: place, page: page, isQuestion: isQuestion,
                       aftermath: aftermath))
  if isQuestion:
    memory.write(isAskingAt, 1'u8)
    result = computer.askAbout(place.player, page)
    memory.write(isAskingAt, 0'u8)
  else: computer.showMessage(page)
  memory.forgetPause
  days.refresh

proc settle(days: LiveDays; place: DayPlace; outcome: Outcome) =
  ## Tell of what has happened, and let happen what follows.
  let id = place.player
  var aftermath = outcome.aftermath
  if outcome.report.isSome:
    let report = outcome.report.get
    let isQuestion = report.kind == asksToLeave
    days.people.readNames(id)
    let isAllowed = days.tell(place, days.market.game.write(report), isQuestion, aftermath)
    if isQuestion:
      days.settle(place, answer(id, report.team, isAllowed))
      return
  days.follow(id, aftermath)
  days.storeAll(id)

proc live(days: LiveDays; id: PlayerId; first = DayStep.low) =
  ## Let a player live his day, from a step on.
  for step in first .. DayStep.high:
    if days.market.player(id).isIdle(step): continue
    let outcome = days.market.takeStep(id, step, days.help, days.forgetsPrime, days.random)
    if outcome == Outcome(): continue
    days.storeAll(id, outcome)
    days.settle(DayPlace(player: id, step: step), outcome)
  days.people.store(id)

proc swapAbilities(days: LiveDays) =
  ## At the end of the day.
  let pair = days.market.game.drawSwap(days.help.others, days.random)
  if pair.isNone: return
  let (one, other) = (pair.get[0], pair.get[1])
  swap(days.market.game.players[one].ability, days.market.game.players[other].ability)
  for id in pair.get: days.people.store(id)

proc begin(days: LiveDays): DayPlace =
  ## Start the day of the first player, or go on where it stood.
  days.refresh
  days.matches.forget
  days.help = days.openHelp
  let pause = days.memory.readPause
  if pause.isNone:
    let today = days.market.today
    if (today.month, today.day) == europeanSpring: days.letIn
    return
  result = pause.get.place
  let isAllowed = days.tell(result, pause.get.page, pause.get.isQuestion, pause.get.aftermath)
  if pause.get.isQuestion:
    let club = days.market.player(result.player).club.get
    days.settle(result, answer(result.player, club, isAllowed))
  else: days.settle(result, Outcome(aftermath: pause.get.aftermath))
  if result.step < DayStep.high: inc result.step
  else: result = DayPlace(player: PlayerId(int(result.player) + 1))

proc passDay(days: LiveDays) =
  let start = days.begin
  for number in int(start.player) ..< days.memory.countPlayers:
    let id = PlayerId(number)
    days.live(id, if id == start.player: start.step else: DayStep.low)
  days.swapAbilities
  days.people.storeRandom

proc passDays*(computer: Computer; forgetsPrime: bool) =
  ## Take over from now on.
  let days = LiveDays(people: computer.newLivePeople, matches: Matches(),
                      forgetsPrime: forgetsPrime)
  computer.standInFor(passDaysAt, proc (computer: Computer; registers: Registers): int32 =
    days.passDay)
