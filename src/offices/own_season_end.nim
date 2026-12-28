## The end of a season in a world.

import ../world/bookkeeping
import own_club_days, own_club_years, own_manager_years, own_people, own_player_years, own_year_end

proc letYearPass*(people: OwnPeople) =
  ## Let everybody be a year older.
  let ending = YearEnd(people: people)
  people.onNewMarket:
    ending.endForPlayers
    ending.endForManagers
    ending.endForClubs
  people.world.letGo(ending.gone)
  people.world.game.isCloseSeason = true

proc endSeason*(people: OwnPeople) =
  ## The same, and let all clubs think about the next season.
  people.letYearPass
  people.planAllSquads
