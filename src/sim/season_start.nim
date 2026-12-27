## What everybody begins a new season with.

import calendar, games, players, random, teams

const
  usualFailure = 5 ## what each of the last ten matches counts for the form of a team, at least
  formMatches = 10
  goodPosition = 20 ## in a division: better ones have more to lose
  positionsPerPoint = 4

func beginSeason*(player: var Player; random: var Random) =
  ## Nothing of the last season counts any more, but what a player did for his country.
  player.schedule = random.below(256)
  player.season = PlayingRecord()
  player.domesticSeason = PlayingRecord()
  player.europeanSeason = PlayingRecord()

func formPerMatch*(game: Game; id: ClubId): int =
  ## How much each of its last ten matches is said to have moved a team, before there was one. All
  ## count as defeats, which are worse for a club that was high in its table.
  result = usualFailure
  if game.isPlayed(id) and not game.isNational(id):
    result += (goodPosition - game.clubs[id].lastPosition) div positionsPerPoint

func beginSeason*(club: var Club; formPerMatch: int) =
  club.recentForm = formMatches * formPerMatch
  club.matchesPlayed = 0

func callsUpAtOnce*(game: Game; id: ClubId): bool =
  ## Does a country name its squad before the season? A person has done that by then, but for the
  ## first season.
  game.isNational(id) and game.isReal(id) and not game.clubs[id].isUnder21 and
    (not game.isLedByHuman(id) or game.seasonsBegun == 1)

iterator daysOfSeason*(today: Date): Date =
  ## Each day from today up to the one before the next season.
  const (lastMonth, lastDay) = (7, 16)
  var date = today
  while true:
    yield date
    date = date.dayAfter
    if (date.month, date.day) == (lastMonth, lastDay): break
