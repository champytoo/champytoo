## What managers have done, note by note.

import std/sequtils
import ../games
import ../competitions/competition_ranks
import ../players/careers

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

func hasLeftLately*(notes: seq[CareerNote]; team: ClubId; reputation, seasonsBegun: int): bool =
  ## Did a manager lose or give up the job at a team, and did not enough time go by since then? The
  ## better known he is, the sooner that is forgotten.
  const (longestGrudge, forgiven, forgivenFor) = (30, 2, 15) # in seasons, and for reputation
  let grudge = longestGrudge - reputation * forgiven div forgivenFor
  for note in notes:
    if note.event in {resigned, dismissed} and note.team == some(team) and
        seasonsBegun - note.season < grudge: return true
  false

func findFinals*(game: Game; qualifiers: CompetitionId): Option[CompetitionId] =
  ## What a country qualifies for in a competition, if it is about that.
  if qualifiers == game.famous[europeanQualifiers]: some(game.famous[europeanChampionship])
  elif qualifiers == game.famous[worldCupQualifiers]: some(game.famous[worldCup])
  else: none(CompetitionId)

func isFinal*(game: Game; note: CareerNote): bool =
  ## Was it the match for the cup itself?
  game.isFinal(note.competition.get, note.number)
