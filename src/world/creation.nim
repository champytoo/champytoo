## A new game, made from the official files alone.

import ../io/official_files
from ../sim/impression import misjudge
import first_days, last_winners, new_competitions, new_people, worlds
export official_files

type
  CreationMistake* = enum
    ## What the original does wrongly, if it is to stay.
    mixedUpClubs ## it takes some clubs for others whose names begin alike
    mixedUpStartDates ## of the managers of clubs and countries
    lostCareers ## those of players with only one name
    wrongCareerYears ## the last seasons of three players have a year that cannot be
    forgottenPrime ## players in their best years seem to be worth less
    ignoredSkills ## stamina and other skills do not count for how good a player seems
    overflowingDemands ## a few players ask for too much money, or for too many years
  LoadingStep* = enum
    ## What is done for a new game, in this order, as the player is told.
    loadCompetitions = "Loading Competition Data", loadTeams = "Loading Team Data"
    loadPlayers = "Loading Player Data", loadManagers = "Loading Manager Data"
    loadNames = "Extra Names", loadFacts = "Match Facts", loadClubHistories = "Club Histories"
    loadPlayerHistories = "Player Histories", loadManagerHistories = "Manager Histories"
    loadCommentary = "Match Commentary", beginGame = "Initializing Game"
  NewWorld* = object
    ## What a player chooses, and what comes from elsewhere.
    leagues*: set[Country]
    choices*: set[GameChoice]
    random*: Random
    readOfficial*: ReadOfficial
    mistakes*: set[CreationMistake]

proc setUp*(wanted: NewWorld): World =
  ## A world that nobody is in.
  result = World(random: wanted.random)
  for country in wanted.leagues: result.game.leagues[country].isPlayed = true
  result.game.choices = wanted.choices
  result.game.isBeingSetUp = true
  result.game.hasForeignerRule = true

proc layOutTrophies(world: World) =
  ## Nobody has won anything yet.
  for month in world.trophies.months.mitems:
    for country, league in world.game.leagues:
      if league.isPlayed: month[country].setLen(league.divisions.len)

const emptySteps* = {loadFacts, loadClubHistories, loadManagerHistories, loadCommentary}
  ## The original makes files then, for which a game here has no need. So the player is not told.

proc load*(world: World; wanted: NewWorld; step: LoadingStep) =
  ## Do one step on the way to the first day of the game, after `setUp`.
  let mistakes = wanted.mistakes
  case step
  of loadCompetitions: world.addCompetitions
  of loadTeams:
    world.addTeams(wanted.readOfficial, mixesUpClubs = mixedUpClubs in mistakes)
    world.addPastFinals(mixesUpClubs = mixedUpClubs in mistakes)
    world.awardLastTitles
  of loadPlayers: world.addPlayers(wanted.readOfficial)
  of loadManagers:
    world.addManagers(wanted.readOfficial, mixesUpDates = mixedUpStartDates in mistakes)
  of loadNames: world.addExtraNames(wanted.readOfficial)
  of loadPlayerHistories:
    world.addCareers(wanted.readOfficial, losesSingleNames = lostCareers in mistakes,
                     keepsWrongYears = wrongCareerYears in mistakes)
  of loadFacts, loadClubHistories, loadManagerHistories, loadCommentary:
    discard # the original makes files for these; here they are empty, or not of this game
  of beginGame:
    world.layOutTrophies
    world.beginGame(misjudge(forgottenPrime in mistakes, ignoredSkills in mistakes),
                    overflowsDemands = overflowingDemands in mistakes)

proc endSetUp*(world: World) =
  ## The game can be played now.
  world.game.isBeingSetUp = false
  world.lastSave = world.game.today

proc create*(wanted: NewWorld): World =
  ## The world on the first day of the game.
  result = wanted.setUp
  for step in LoadingStep: result.load(wanted, step)
  result.endSetUp
