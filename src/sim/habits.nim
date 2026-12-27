## What a player did in his last matches, which says how he plays now and where.

import players

const
  ratingCount* = 10
  placeCount* = 20
  lineWidth = 5

type
  TeamSort* = enum
    forClub, forCountry
  Column* = enum
    ## Where across the pitch.
    onLeft, inMiddle, onRight
  PastPlace* = object
    line*: int ## 0 is the goal, and 6 the attack
    column*: Column
  Habits* = object
    ## The latest comes first.
    ratings*: array[TeamSort, array[ratingCount, int]]
    places*: array[placeCount, PastPlace]

func note[T](list: var openArray[T]; item: T) =
  ## Put something before all others, and forget the oldest.
  for i in countdown(list.high, 1): list[i] = list[i - 1]
  list[0] = item

func noteRating*(habits: var Habits; player: var Player; team: TeamSort; rating: int) =
  ## Note how well he played. The form is the sum of what is noted.
  habits.ratings[team].note(rating)
  var sum = 0
  for noted in habits.ratings[team]: sum += noted
  case team
  of forClub: player.form = sum
  of forCountry: player.nationalForm = sum

func toPastPlace(place: int): PastPlace =
  if place == 0: return PastPlace(line: 0, column: inMiddle)
  result.line = (place - 1) div lineWidth + 1
  result.column = case (place - 1) mod lineWidth
    of 0: onLeft
    of lineWidth - 1: onRight
    else: inMiddle

func settleIn*(habits: var Habits; place: int) =
  ## Let him have played in all of his last matches at a place of a formation.
  for noted in habits.places.mitems: noted = place.toPastPlace
