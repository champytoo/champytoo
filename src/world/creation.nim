## A new game, made from the official files alone.

import ../io/official_files
import first_days, new_competitions, new_people, worlds
export official_files

type
  CreationMistake* = enum
    ## What the original does wrongly, if it is to stay.
    mixedUpClubs ## it takes some clubs for others whose names begin alike
    mixedUpStartDates ## of the managers of clubs and countries
    lostCareers ## those of players with only one name
    wrongCareerYears ## the last seasons of three players have a year that cannot be
    forgottenPrime ## players in their best years seem to be worth less
  NewWorld* = object
    ## What a player chooses, and what comes from elsewhere.
    leagues*: set[Country]
    random*: Random
    readOfficial*: ReadOfficial
    mistakes*: set[CreationMistake]

const firstPrices = 1.0 ## the level of all prices, which rises with each season

proc setUp*(wanted: NewWorld): World =
  ## A world that nobody is in.
  result = World(random: wanted.random)
  for country in wanted.leagues: result.game.leagues[country].isPlayed = true
  result.game.priceLevel = firstPrices
  result.game.isBeingSetUp = true
  result.game.hasForeignerRule = true

proc layOutTrophies(world: World) =
  ## Nobody has won anything yet.
  for month in world.trophies.months.mitems:
    for country, league in world.game.leagues:
      if league.isPlayed: month[country].setLen(league.divisions.len)

proc create*(wanted: NewWorld): World =
  ## The world on the first day of the game.
  let mistakes = wanted.mistakes
  result = wanted.setUp
  result.addCompetitions
  result.addTeams(wanted.readOfficial, mixesUpClubs = mixedUpClubs in mistakes)
  result.addPastFinals(mixesUpClubs = mixedUpClubs in mistakes)
  result.addPlayers(wanted.readOfficial)
  result.addManagers(wanted.readOfficial, mixesUpDates = mixedUpStartDates in mistakes)
  result.addExtraNames(wanted.readOfficial)
  result.addCareers(wanted.readOfficial, losesSingleNames = lostCareers in mistakes,
                    keepsWrongYears = wrongCareerYears in mistakes)
  result.layOutTrophies
  result.beginGame(forgetsPrime = forgottenPrime in mistakes)
  result.game.isBeingSetUp = false
