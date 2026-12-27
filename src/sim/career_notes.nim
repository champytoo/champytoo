## What managers have done, note by note.

import std/sequtils
import careers, competition_ranks, games

type
  CareerEvent* = enum
    ## What a note is about. The original never makes those without a use.
    tookOver, resigned, dismissed ## the job at a team
    reachedRound ## of a cup
    leftCup, wonCompetition
    finishedLeague ## at a place in the table
    wasPromoted, wasRelegated ## to a division
    unusedEvent, secondUnusedEvent
    soldPlayer, signedPlayer
    managerOfTheMonth, managerOfTheYear
    earnedPoints ## in a whole season
    thirdUnusedEvent
  Deal* = object
    ## A player who came or went.
    firstName*, secondName*: string
    club*: ClubId ## the other one
    arrival*: Arrival ## how he changed clubs
  CareerNote* = object
    team*: Option[ClubId] ## that the manager had then
    date*: Date
    season*: int ## since the game began, from 1
    event*: CareerEvent
    competition*: Option[CompetitionId] ## the division if it is about a new job
    number*: int ## the round, the place or the points
    deal*: Deal
  CareerTopic* = enum
    ## Which notes to read.
    entireCareer, jobChanges, competitionProgress, competitionsWon, leaguePositions,
    promotionsAndRelegations, playersSold, playersSigned, managerAwards, performancePoints

const topicEvents: array[CareerTopic, set[CareerEvent]] = [
  {low(CareerEvent) .. high(CareerEvent)}, {tookOver .. dismissed},
  {reachedRound .. wonCompetition}, {wonCompetition}, {finishedLeague}, {wasPromoted, wasRelegated},
  {soldPlayer}, {signedPlayer}, {managerOfTheMonth, managerOfTheYear}, {earnedPoints}]

func about*(notes: seq[CareerNote]; topic: CareerTopic): seq[CareerNote] =
  ## Only the notes that belong to a topic.
  notes.filterIt(it.event in topicEvents[topic])

func findFinals*(game: Game; qualifiers: CompetitionId): Option[CompetitionId] =
  ## What a country qualifies for in a competition, if it is about that.
  if qualifiers == game.famous[europeanQualifiers]: some(game.famous[europeanChampionship])
  elif qualifiers == game.famous[worldCupQualifiers]: some(game.famous[worldCup])
  else: none(CompetitionId)

func isFinal*(game: Game; note: CareerNote): bool =
  ## Was it the match for the cup itself?
  game.isFinal(note.competition.get, note.number)
