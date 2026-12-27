## What the days bring to clubs, in the place of the original's.

import std/options
import ../sim/[calendar, club_weeks, deadlines, eligibility, games, random, squad_changes,
               squads, teams, transfer_windows, unseen_matches, wage_limits]
import ../ui/deadline_news
import club_records_bridge, completion_bridge, computer, followed_game, guest_memory,
    injuries_bridge, layout, live_game, live_random, live_records, live_tables,
    market_bridge, page_display, processor, stand_ins

const
  passDayAt* = 0x7B000'u32
  goShoppingAt* = 0x7BB28'u32
  (deadlinesAt, deadlinesDoneAt) = (0x7BB45'u32, 0x7BE11'u32) ## a part of it, before the shopping
  planningDays = 25 .. 31 ## of May, on the Monday
  monthsWithoutMatches = 6 .. 8
  isToldAt = 0x32'u32 ## in a country, for this day
  isStopped = 0xA44961'u32.listed ## whether the days go by only when the player says so

type ClubDays = ref object
  ## The game, which is only brought up to date each day.
  live: LiveMarket
  followed: FollowedGame
  game: Game
  random: Random

template computer(days: ClubDays): Computer = days.live.computer

proc refresh(days: ClubDays) =
  days.followed.refresh(days.game)
  days.random = days.computer.memory.readRandom

proc callOriginal(days: ClubDays; action: proc () {.gcsafe.}) =
  ## Let something else happen in the middle of the day.
  days.computer.memory.writeRandom(days.random)
  action()
  days.refresh

proc keepAccounts(days: ClubDays; id: ClubId) =
  ## The money of a club, and how good its squad is.
  let memory = days.computer.memory
  let today = days.game.today.get
  let standing = memory.readStanding(days.game, id)
  days.game.clubs[id].adjustWageLimit(days.game.affordableWage(id, standing))
  if days.game.weekday == sunday:
    days.game.rateSquad(id)
    let week = Week(crowds: memory.readCrowds(id),
                    matches: memory.countMatches(days.game.clubs[id].division))
    days.game.payWeek(id, week, days.random)
  if today.day == monthDays(today.year, today.month):
    days.game.clubs[id].closeMonth(days.game.isPlayed(id))
  memory.writeClub(id, days.game.clubs[id])

proc makeUpMatches(days: ClubDays; id: ClubId) =
  ## Let the players of a club have a week that nobody sees.
  let memory = days.computer.memory
  let premier = days.game.famous[englishPremier]
  var week = UnseenWeek(club: id, others: memory.readOthers, random: days.random)
  for player in days.game.clubs[id].squadPlayers:
    week.habits.add memory.readHabits(player)
    week.cameTooLate.add memory.readEligibility(player, premier) == waitsForNextSeason
  swap(week.game, days.game)
  week.passWeek
  swap(week.game, days.game)
  days.random = week.random
  for place, habits in week.habits:
    let player = days.game.clubs[id].squad[place].get
    memory.writePlayer(player, days.game.players[player])
    memory.writeHabits(player, habits)
  for exchange in week.exchanges: memory.write(exchange)

func hasUnseenMatches(game: Game; id: ClubId): bool =
  game.isReal(id) and not game.isNational(id) and not game.isPlayed(id) and
    game.clubs[id].squadSize > 0 and game.weekday == sunday and
    game.today.get.month notin monthsWithoutMatches

proc passDay(days: ClubDays) =
  ## Everything about clubs that happens each day, one after the other.
  let computer = days.computer
  days.refresh
  let today = days.game.today.get
  for id in days.game.clubs.ids:
    let isNational = days.game.isNational(id)
    if not isNational and days.game.isReal(id): days.keepAccounts(id)
    if days.game.isLedByHuman(id): days.callOriginal(proc () = computer.noteBest(id))
    if isNational:
      days.game.clubs[id].bidInterval = days.game.countBidInterval(id, today)
      computer.memory.writeClub(id, days.game.clubs[id])
    if days.game.hasUnseenMatches(id): days.makeUpMatches(id)
  computer.memory.writeRandom(days.random)
  if today.month == 5 and today.day in planningDays and days.game.weekday == monday:
    days.live.planAllSquads

proc tellDeadlines(computer: Computer; forgetsReopening: bool) =
  ## Tell every person who leads a club of the deadlines in its country, once for each country.
  let memory = computer.memory
  let game = memory.readGame
  for id, club in game.clubs:
    if club.isNational or not game.isLedByHuman(id): continue
    let country = club.nation.get
    let place = country.placeOf.address + isToldAt
    if memory.read(place, int16) != 0: continue
    let news = game.findDeadlineNews(country, forgetsReopening)
    if news == some(lastDay): memory.write(isStopped, 1'u8)
    if news.isSome: computer.showMessage(game.tellDeadline(country, news.get))
    memory.write(place, 1'i16)

proc passClubDays*(live: LiveMarket; forgetsReopening: bool) =
  ## Take over from now on. `forgetsReopening` keeps a bug, see `findDeadlineNews`.
  let computer = live.computer
  let days = ClubDays(live: live, followed: computer.memory.followGame)
  computer.standInFor(passDayAt, proc (computer: Computer; registers: Registers): int32 =
    days.passDay)
  computer.standInForPart(deadlinesAt, deadlinesDoneAt, proc (computer: Computer) =
    computer.tellDeadlines(forgetsReopening))
