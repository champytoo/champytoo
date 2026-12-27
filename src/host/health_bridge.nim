## A day in the life of all players, in the place of the original's routine: health, bans,
## contracts, wishes and loans. The news about it are the port's too, on the original's pages for
## messages.
##
## A person can take as long as they want to read a page. See `day_pause` for what happens if the
## game is saved meanwhile.

import std/options
import ../sim/[development, games, health_days, market, player_days, profiles, random, reports,
               squads, wishes]
import ../ui/[display, report_texts]
import computer, day_pause, fixture_list, followed_game, guest_memory,
    health_help, layout, live_game, live_random, messages, player_questions, processor, stand_ins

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
  computer: Computer
  followed: FollowedGame
  market: Market
  matches: Matches
  help: HealthHelp
  random: Random

template memory(days: LiveDays): GuestMemory = days.computer.memory

proc refresh(days: LiveDays) =
  ## See what others have changed. The talks between clubs do not matter for the rules here.
  days.random = days.memory.readRandom
  if days.market.game.clubs.len == days.memory.count(clubTable):
    days.followed.refresh(days.market.game)
    days.market.lookAgain
  else:
    var game: Game
    days.followed.refresh(game)
    let towns = newSeq[string](game.clubs.len) # nor does it matter who comes from the same one
    days.market = openMarket(game, towns, nil)
  for club in days.market.game.clubs.ids:
    for id in days.market.club(club).squadPlayers:
      if int(id) >= days.memory.countPlayers: days.memory.addMadeUpPlayer(days.market.game, id)

proc store(days: LiveDays; id: PlayerId) =
  days.followed.storePlayer(days.market.game, id)

proc storeAll(days: LiveDays; id: PlayerId; outcome = Outcome()) =
  ## Let the original know all that has changed since the player before.
  days.store(id)
  for other in outcome.affected: days.store(other)
  if outcome.manager.isSome: days.followed.storeManager(days.market.game, outcome.manager.get)
  days.memory.writeRandom(days.random)

func profile(player: Player): Profile =
  ## What others are compared with when somebody has to become as good as an injured player was.
  Profile(nation: player.nation, ability: player.ability, potential: player.potential,
          born: player.born, positions: player.positions, sides: player.sides,
          attributes: player.attributes, morale: player.morale)

proc openHelp(days: LiveDays): HealthHelp =
  template askOriginal(answer: untyped): untyped =
    {.cast(noSideEffect).}: answer # the rules see only the answer
  let computer = days.computer
  result.others = Others(count: days.memory.countPlayers,
    look: proc (id: PlayerId): Profile = askOriginal(days.market.player(id).profile))
  result.countDaysToMatch = proc (team: ClubId): Option[int] =
    askOriginal(days.matches.countDays(computer, team, days.market.today))
  result.countDaysToSeason = proc (club: ClubId): Option[int] =
    askOriginal(computer.countDaysToSeason(club, days.market.today))
  result.isAwayWithCountry = proc (player: PlayerId): bool =
    askOriginal(computer.isAwayWithCountry(player))
  result.findDuty = proc (nation: ClubId): Option[Duty] = askOriginal(computer.findDuty(nation))
  result.withdraw = proc (market: var Market; id: PlayerId; takesShirt: bool) =
    askOriginal:
      days.store(id)
      computer.sendHome(id, market.player(id).nation.get, takesShirt)
      days.followed.refresh(market.game)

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
    days.computer.call(releaseAt, {eax: int(id), edx: int(nowhere)})
  of returnsFromLoan: days.computer.call(endLoanAt, {eax: int(id)})
  of joinsReserves:
    const nothing = 0
    let reserves = days.market.club(club).reserves.get
    days.computer.call(transferAt, {eax: int(id), edx: int(reserves), ebx: toReserves},
                       nothing, nothing, nothing, nothing, nothing, nothing, int(noTextAt))
  days.refresh

proc tell(days: LiveDays; place: DayPlace; page: Message; isQuestion: bool;
          aftermath: Aftermath): bool =
  ## Show a page. Returns the answer, if it is a question.
  let (computer, memory) = (days.computer, days.memory)
  memory.note(DayPause(place: place, page: page, isQuestion: isQuestion,
                       aftermath: aftermath))
  if isQuestion:
    memory.write(isAskingAt, 1'u8)
    result = computer.askAbout(place.player, page)
    memory.write(isAskingAt, 0'u8)
  else: computer.showMessage(page)
  memory.forgetPause
  days.refresh

proc nameFor(days: LiveDays; id: PlayerId) =
  ## Find out the names that a report about a player may need. Usually nobody knows them here.
  let memory = days.memory
  template game: untyped = days.market.game
  game.players[id] = memory.readPlayer(id)
  for club in [game.players[id].club, game.players[id].loanClub, game.players[id].nation]:
    if club.isSome: game.clubs[club.get] = memory.readClub(club.get)

proc settle(days: LiveDays; place: DayPlace; outcome: Outcome) =
  ## Tell of what has happened, and let happen what follows.
  let id = place.player
  var aftermath = outcome.aftermath
  if outcome.report.isSome:
    let report = outcome.report.get
    let isQuestion = report.kind == asksToLeave
    days.nameFor(id)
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
    let outcome = days.market.takeStep(id, step, days.help, days.random)
    if outcome == Outcome(): continue
    days.storeAll(id, outcome)
    days.settle(DayPlace(player: id, step: step), outcome)
  days.store(id)

proc swapAbilities(days: LiveDays) =
  ## At the end of the day.
  let pair = days.market.game.drawSwap(days.help.others, days.random)
  if pair.isNone: return
  let (one, other) = (pair.get[0], pair.get[1])
  swap(days.market.game.players[one].ability, days.market.game.players[other].ability)
  for id in pair.get: days.store(id)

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
  days.memory.writeRandom(days.random)

proc passDays*(computer: Computer) =
  ## Take over from now on.
  let days = LiveDays(computer: computer, followed: computer.memory.followGame, matches: Matches())
  computer.standInFor(passDaysAt, proc (computer: Computer; registers: Registers): int32 =
    days.passDay)
