## Until when players may change clubs in each country, and what managers hear of it.

import std/options
import ../[calendar, games]

# --- Transfer windows ---
# Until when players may change clubs in each country.

const
  daily = 1 ## the days between two bids of a club on the last day
  hurried = 5 ## and during the week before it
  summer = 18
  usual = 28
  hurriedDays = 6
  firstYear = 1997 ## in which the clubs are not in a hurry even in summer
  newSeasonDay = (7, 16) ## the month and the day from which the next deadline counts

func findCountry(game: Game; nation: ClubId): Option[Country] =
  ## The country with leagues whose first team it is.
  for country, league in game.leagues:
    if league.nations.len > 0 and league.nations[0] == nation: return some(country)
  none(Country)

func endYear(date: Date): int =
  ## The year in which a season ends, if the date belongs to it.
  date.year + (if (date.month, date.day) >= newSeasonDay: 1 else: 0)

func lastFriday(date: Date): Date =
  ## That day or the last Friday before it.
  result = date
  while result.weekday != friday: result = result.dayBefore

func findDeadline(game: Game; nation: ClubId; date, today: Date): Date =
  ## The last day of the season on which a player can come to a country. In Spain there are two: one
  ## in autumn, and another once half of January is over.
  let year = date.endYear
  let country = game.findCountry(nation)
  func on(day, month: int; year = year): Date = Date(day: day, month: month, year: year)
  let latest =
    if country.isNone: on(monthDays(year, 2), 2)
    else:
      case country.get
      of england, scotland: on(31, 3)
      of germany: on(9, 2)
      of italy: on(31, 1)
      of spain:
        if on(15, 1, today.endYear) < today: on(31, 1)
        else: on(30, 9, date.year)
      of netherlands: on(15, 1)
      of france, belgium, portugal: on(monthDays(year, 2), 2)
  latest.lastFriday

func isSeasonOver(date, today: Date): bool =
  ## Is it so late in the season that the deadline does not matter any more?
  Date(day: 20, month: 5, year: date.endYear) < today

func countBidInterval*(game: Game; nation: ClubId; date, today: Date): int =
  ## How many days go by between two bids of a club in a country, at a date that is not far away. 1
  ## on the last day before the deadline, and 0 after it. All as it is seen on another day, `today`.
  let deadline = game.findDeadline(nation, date, today)
  if not date.isSeasonOver(today):
    if deadline < date: return 0
    if deadline == date: return daily
    if date.daysUntil(deadline) < hurriedDays: return hurried
  if today.year != firstYear and date.month in 6 .. 8: summer else: usual

func countBidInterval*(game: Game; nation: ClubId; date: Date): int =
  ## The same as it is seen now.
  game.countBidInterval(nation, date, game.today.get)

# --- Deadlines ---
# What the managers of a country hear when its clubs may no longer change players, or may again.

type DeadlineNews* = enum
  reopened, twoWeeksLeft, lastDay, passed

func wasOpenYesterday(game: Game; country: ClubId; forgets: bool): bool =
  ## `forgets` looks at yesterday as if today's rule had been in force already, like the original.
  let today = game.today.get
  let yesterday = today.dayBefore
  game.countBidInterval(country, yesterday, if forgets: today else: yesterday) > 0

func findDeadlineNews*(game: Game; country: ClubId; forgetsReopening = false):
                       Option[DeadlineNews] =
  ## What there is to tell today. The original never finds that clubs may change players again.
  template isOpen(days: int): bool =
    game.countBidInterval(country, game.today.get.daysLater(days)) > 0
  let wasOpen = game.wasOpenYesterday(country, forgetsReopening)
  if isOpen(0):
    if not wasOpen: some(reopened)
    elif isOpen(14) and not isOpen(15): some(twoWeeksLeft)
    elif not isOpen(1): some(lastDay)
    else: none(DeadlineNews)
  elif wasOpen: some(passed)
  else: none(DeadlineNews)
