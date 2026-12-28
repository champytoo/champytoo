## What the days bring to clubs, in the place of the original's.

import std/options
import ../mode/club_days
import ../original_saves/[guest_memory, layout, live_game, live_random, live_records, live_tables]
import ../sim/eligibility
import ../ui/deadline_news
import club_records_bridge, completion_bridge, computer, followed_game, injuries_bridge,
    market_bridge, page_display, processor, stand_ins

const
  passDayAt* = 0x7B000'u32
  goShoppingAt* = 0x7BB28'u32
  daysWorkAt = 0x7BB40'u32
  (deadlinesAt, deadlinesDoneAt) = (0x7BB45'u32, 0x7BE11'u32) ## a part of it, before the shopping
  isToldAt = 0x32'u32 ## in a country, for this day; in a club, whether it has planned
  isStopped = 0xA44961'u32.listed ## whether the days go by only when the player says so

type LiveClubDays = ref object of ClubDays
  ## The clubs of the game in progress. They are only brought up to date each day.
  live: LiveMarket
  followed: FollowedGame
  current: Game
  luck: Random

template computer(days: LiveClubDays): Computer = days.live.computer

template memory(days: LiveClubDays): GuestMemory = days.computer.memory

proc refresh(days: LiveClubDays) =
  days.followed.refresh(days.current)
  days.luck = days.memory.readRandom

template storeLuck(days: LiveClubDays) = days.memory.writeRandom(days.luck)

method game(days: LiveClubDays): var Game = days.current

method random(days: LiveClubDays): var Random = days.luck

method findPlace(days: LiveClubDays; club: ClubId): Option[TablePlace] =
  days.memory.readStanding(days.current, club)

method readWeek(days: LiveClubDays; club: ClubId): Week =
  Week(crowds: days.memory.readCrowds(club),
       matches: days.memory.countMatches(days.current.clubs[club].division))

method store(days: LiveClubDays; club: ClubId) =
  days.memory.writeClub(club, days.current.clubs[club])

method noteBest(days: LiveClubDays; club: ClubId) =
  days.storeLuck
  days.computer.noteBest(club)
  days.refresh

method openWeek(days: LiveClubDays; club: ClubId): UnseenWeek =
  let memory = days.memory
  let premier = days.current.famous[englishPremier]
  result = UnseenWeek(club: club, others: memory.readOthers)
  for player in days.current.clubs[club].squadPlayers:
    result.habits.add memory.readHabits(player)
    result.cameTooLate.add memory.readEligibility(player, premier) == waitsForNextSeason

method storeWeek(days: LiveClubDays) =
  let memory = days.memory
  for place, habits in days.week.habits:
    let player = days.current.clubs[days.week.club].squad[place].get
    memory.writePlayer(player, days.current.players[player])
    memory.writeHabits(player, habits)
  for exchange in days.week.exchanges: memory.write(exchange)

method planAllSquads(days: LiveClubDays) =
  days.storeLuck
  days.live.planAllSquads
  days.refresh

func placeOfTold(country: ClubId): Address = country.placeOf.address + isToldAt

method wasTold(days: LiveClubDays; country: ClubId): bool =
  days.memory.read(country.placeOfTold, int16) != 0

method noteTold(days: LiveClubDays; country: ClubId) =
  days.memory.write(country.placeOfTold, 1'i16)

method tell(days: LiveClubDays; country: ClubId; news: DeadlineNews) =
  days.computer.showMessage(days.memory.readGame.tellDeadline(country, news))
  days.refresh

method stopGoingOn(days: LiveClubDays) = days.memory.write(isStopped, 1'u8)

proc forgetWork(computer: Computer) =
  ## Nobody has been told of anything today, and no club has planned.
  let memory = computer.memory
  for number in 0 ..< memory.count(clubTable):
    memory.write(ClubId(number).placeOf.address + isToldAt, 0'i16)

proc passClubDays*(live: LiveMarket; forgetsReopening: bool) =
  ## Take over from now on. `forgetsReopening` keeps a bug, see `findDeadlineNews`.
  let computer = live.computer
  let days = LiveClubDays(live: live, followed: computer.memory.followGame)
  computer.standInFor(passDayAt, proc (computer: Computer; registers: Registers): int32 =
    days.refresh
    days.passDay
    days.storeLuck)
  computer.standInForPart(daysWorkAt, deadlinesAt, proc (computer: Computer) =
    computer.forgetWork)
  computer.standInForPart(deadlinesAt, deadlinesDoneAt, proc (computer: Computer) =
    days.refresh
    days.tellDeadlines(forgetsReopening))
