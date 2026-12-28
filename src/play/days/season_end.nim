## The end of a season in a world.

import ../../world/bookkeeping
import club_days, club_years, everybody, manager_years, player_years, year_end

proc letYearPass*(people: People) =
  ## Let everybody be a year older.
  let ending = YearEnd(people: people)
  people.onNewMarket:
    ending.endForPlayers
    ending.endForManagers
    ending.endForClubs
  people.world.letGo(ending.gone)
  people.world.game.isCloseSeason = true

proc endSeason*(people: People) =
  ## The same, and let all clubs think about the next season.
  people.letYearPass
  people.planAllSquads
