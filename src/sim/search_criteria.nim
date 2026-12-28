## What somebody can look for in a search for players.

import std/math
import games, skills, teams

type
  Question* = enum
    ## What is asked about the players, in the order of the buttons.
    statusQuestion, positionQuestion, sideQuestion, ageQuestion, valueQuestion, placeQuestion,
    availabilityQuestion, injuryQuestion, orderQuestion, wordsQuestion
  # The answers to each question, in the order of the clicks. The first one is the usual one.
  WantedStatus* = enum
    anyStatus, listedForSale, listedForLoan, freeTransfer, outOfContract, lastSeason
  WantedPosition* = enum
    anyPosition, goalkeepers, defenders, midfielders, attackers
  WantedSide* = enum
    anySide, centralSide, rightSided, leftSided
  WantedAge* = enum
    anyAge, from15To19, from15To24, from20To29, from25To29, from30
  WantedValue* = enum
    anyValue, noFee, upTo25k, upTo50k, upTo100k, upTo250k, upTo500k, upTo1m, upTo2m, upTo5m
  WantedPlace* = enum
    basedAtHome, fromEuropeanUnion, basedAbroad, interestedAbroad, homePlayersAbroad, anywhere,
    homePlayers, firstLeagueScout, secondLeagueScout, thirdLeagueScout, europeanScout, worldScout
  SearchOrder* = enum
    byValue, byRating, byForm, byGoals, byAssists, byCaps
  Limit* = enum
    least, most
  SkillLimits* = array[Attribute, array[Limit, int]]
  Criteria* = object
    status*: WantedStatus
    position*: WantedPosition
    side*: WantedSide
    age*: WantedAge
    value*: WantedValue
    place*, usualPlace*: WantedPlace
    onlyAvailable*, onlyFit*: bool
    order*: SearchOrder
    hasWords*: bool ## a name has to begin with what was typed
    skills*: SkillLimits

const searchedSkills* = [
  adaptability, aggression, creativity, determination, dribbling, flair, heading, influence,
  injuryProneness, offTheBall, pace, passing, positioning, setPieces, shooting, stamina, strength,
  tackling, technique] ## those that a search can have limits for, in the order of their page

func anySkills*(): SkillLimits =
  ## The limits that every player fits in.
  result = default(SkillLimits)
  for limits in result.mitems: limits = [least: leastSkill, most: mostSkill]

func usualCriteria*(place: WantedPlace): Criteria =
  ## The criteria before anything is chosen, for somebody who usually looks at this place.
  Criteria(place: place, usualPlace: place, skills: anySkills())

func usualPlace*(game: Game; team: ClubId; isShortlist: bool): WantedPlace =
  ## Where a search begins to look: a club at home, a national team among its own.
  if game.isNational(team): homePlayers elif isShortlist: anywhere else: basedAtHome

func scout*(place: WantedPlace): Option[int] =
  ## Which one of a club's scouts is asked, if it is one.
  if place >= firstLeagueScout: some(ord(place) - ord(firstLeagueScout)) else: none(int)

func turn[T: enum | bool](answer: var T; step: int) =
  answer = T(floorMod(ord(answer) + step, ord(high(T)) + 1))

func turn*(criteria: var Criteria; question: Question; step: int) =
  ## Go on to the next answer to a question, or back with a step of -1.
  case question
  of statusQuestion: criteria.status.turn(step)
  of positionQuestion: criteria.position.turn(step)
  of sideQuestion: criteria.side.turn(step)
  of ageQuestion: criteria.age.turn(step)
  of valueQuestion: criteria.value.turn(step)
  of placeQuestion: criteria.place.turn(step)
  of availabilityQuestion: criteria.onlyAvailable.turn(step)
  of injuryQuestion: criteria.onlyFit.turn(step)
  of orderQuestion: criteria.order.turn(step)
  of wordsQuestion: criteria.hasWords.turn(step)

func isUsual*(criteria: Criteria; question: Question): bool =
  ## Is the answer the one before anything is chosen?
  case question
  of statusQuestion: criteria.status == anyStatus
  of positionQuestion: criteria.position == anyPosition
  of sideQuestion: criteria.side == anySide
  of ageQuestion: criteria.age == anyAge
  of valueQuestion: criteria.value == anyValue
  of placeQuestion: criteria.place == criteria.usualPlace
  of availabilityQuestion: not criteria.onlyAvailable
  of injuryQuestion: not criteria.onlyFit
  of orderQuestion: criteria.order == byValue
  of wordsQuestion: not criteria.hasWords
