## A new game, made from the official files alone.

import ../io/official_files
import ../sim/bugs
from ../sim/transfers/impression import misjudge
import first_days, last_winners, new_competitions, new_people, worlds
export bugs, official_files

type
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
    kept*: set[Bug] ## of the original that stay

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
  let kept = wanted.kept
  case step
  of loadCompetitions: world.addCompetitions
  of loadTeams:
    world.addTeams(wanted.readOfficial, mixesUpClubs = mixedUpClubs in kept)
    world.addPastFinals(mixesUpClubs = mixedUpClubs in kept)
    world.awardLastTitles
  of loadPlayers: world.addPlayers(wanted.readOfficial)
  of loadManagers:
    world.addManagers(wanted.readOfficial, mixesUpDates = mixedUpStartDates in kept)
  of loadNames: world.addExtraNames(wanted.readOfficial)
  of loadPlayerHistories:
    world.addCareers(wanted.readOfficial, losesSingleNames = lostCareers in kept,
                     keepsWrongYears = wrongCareerYears in kept)
  of loadFacts, loadClubHistories, loadManagerHistories, loadCommentary:
    discard # the original makes files for these; here they are empty, or not of this game
  of beginGame:
    world.layOutTrophies
    world.beginGame(misjudge(forgottenPrime in kept, ignoredSkills in kept),
                    kept)

proc endSetUp*(world: World) =
  ## The game can be played now.
  world.game.isBeingSetUp = false
  world.lastSave = world.game.today

proc create*(wanted: NewWorld): World =
  ## The world on the first day of the game.
  result = wanted.setUp
  for step in LoadingStep: result.load(wanted, step)
  result.endSetUp
