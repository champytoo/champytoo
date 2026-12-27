## What happens on each day of a football year, and in which order.
##
## A year ends on July 15th at the latest, and the next one begins the day after.

import games

type
  DayStep* = enum
    ## What a day brings, in this order. The days before the player goes on from the main menu are
    ## its morning, the rest is its evening.
    newSeasonBegins ## its calendar, and what each club expects of it
    competitionsGoOn ## draws, and what the matches of yesterday have decided
    clubsLiveOn, playersLiveOn, boardsDecide
    nextMatchesAreTold ## to people who have waited for long
    countriesNameSquads, clubsLookForPlayers
    newYearIsSaved
    dayIsPlanned ## whether the season ends today, and whether the player has to do something
    menuOpens, squadsAreChecked, menuCloses
    seasonIsSaved, longGameIsSaved
    matchesAreMoved ## those that cannot be played today
    matchesArePlayed, tablesAreOrdered, moreMatchesAreMoved, talksGoOn
    awardsOfMonthAreGiven, awardsOfMonthAreShown
    belgiansFinish, dutchFinish, spaniardsFinish ## leagues with more to decide after the last match
    awardsOfYearAreGiven, awardsOfYearAreShown
    gameIsOver ## it knows no years after 2026
    seasonEnds ## everybody is a year older
    booksAreClosed ## all that was counted this season becomes the past
    dayEnds
  YearDay* = object
    ## What decides about a day.
    today*, lastTurn*, lastSaved*: Date
    isCloseSeason*: bool ## the season is over, and the next one has not begun
    hasPerson*: bool ## does anybody lead a team?
    leagues*: set[Country] ## that are played
    plan*: DayPlan
  DayPlan* = object
    ## What the morning found out.
    endsSeason*, endsYear*: bool ## and both still say so on the morning after it
    waitsForPlayer*: bool ## the main menu opens
  Outlook* = object
    ## What the calendar has for the days to come, for the plan of a day.
    hasMatches*: bool ## of this season, that are not friendly
    hasMatchToday*: bool ## of a person's team
    daysToCountry*: Option[int] ## until a national team plays that a person leads
    wantsMenu*: bool ## the player has asked for it with a key

const
  (yearEnd, yearStart) = ((day: 15, month: 7), (day: 16, month: 7))
  summer = 6 .. 7 ## months without awards
  lastYear* = 2026
  longTime = 28 ## days without a save
  longTurn = 7 ## days after which the main menu opens anyway
  squadNotice = 10 ## days before a match of a national team

func isOn(date: Date; day: tuple[day, month: int]): bool = (date.day, date.month) == day

func isYearStart*(date: Date): bool = date.isOn(yearStart)

func hasSummerTournament(today: Date): bool =
  ## Is this a year of a world or a European championship?
  let isAfterStart = (today.month, today.day) >= (yearStart.month, yearStart.day)
  let season = if isAfterStart: today.year else: today.year - 1
  season mod 2 != 0

func endsSeason(day: YearDay; outlook: Outlook): bool =
  ## The season ends when everything is played, but not before a summer tournament is over.
  if day.isCloseSeason: return false
  day.today.isOn(yearEnd) or not outlook.hasMatches and
    (not day.today.hasSummerTournament or (day.today.month, day.today.day) > (7, 14))

func planDay*(day: YearDay; outlook: Outlook): DayPlan =
  ## Find out in the morning what the day is about.
  result.endsSeason = day.endsSeason(outlook)
  result.endsYear = day.today.isOn(yearEnd)
  result.waitsForPlayer = day.plan.waitsForPlayer or result.endsSeason or result.endsYear or
    outlook.wantsMenu or day.lastTurn.daysUntil(day.today) == longTurn or
    outlook.hasMatchToday or outlook.daysToCountry == some(squadNotice)

func isLastOfMonth(date: Date): bool = date.dayAfter.day == 1

func happens(step: DayStep; day: YearDay): bool =
  ## Does a day have this step?
  let plan = day.plan
  let hasNews = day.hasPerson and (plan.endsSeason or plan.endsYear)
  case step
  of newSeasonBegins: day.today.isYearStart
  of competitionsGoOn .. countriesNameSquads, dayIsPlanned: true
  of clubsLookForPlayers:
    not (plan.endsSeason or plan.endsYear or day.today.isYearStart)
  of newYearIsSaved, seasonIsSaved: hasNews
  of menuOpens, squadsAreChecked, menuCloses: plan.waitsForPlayer
  of longGameIsSaved: day.hasPerson and day.lastSaved.daysUntil(day.today) == longTime
  of matchesAreMoved .. talksGoOn, dayEnds: true
  of awardsOfMonthAreGiven, awardsOfMonthAreShown:
    day.today.isLastOfMonth and day.today.month notin summer
  of belgiansFinish: plan.endsSeason and belgium in day.leagues
  of dutchFinish: plan.endsSeason and netherlands in day.leagues
  of spaniardsFinish: plan.endsSeason and spain in day.leagues
  of awardsOfYearAreGiven, awardsOfYearAreShown, seasonEnds: plan.endsSeason
  of gameIsOver: plan.endsSeason and day.today.year == lastYear
  of booksAreClosed: plan.endsYear

func following*(day: YearDay; step: DayStep): DayStep =
  ## What comes after a step. The date has changed already when a day has ended.
  result = step
  while true:
    result = if result == high(DayStep): low(DayStep) else: succ(result)
    if result.happens(day): return
