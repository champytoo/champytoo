## What a player did in his last matches, which says how he plays now and where.

import ../[players, random]
import ../teams/formations

const
  ratingCount* = 10
  middlingRating* = 7 ## also that of a substitute who stays on the bench

type
  TeamSort* = enum
    forClub, forCountry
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

func drawMiddling*(random: var Random): int =
  ## What counts as the rating of somebody who was not in the team.
  middlingRating + random.below(3) - random.below(4)

func toPastPlace(place: Place): PastPlace =
  if place == goalPlace: return PastPlace(line: 0, column: inMiddle)
  result.line = int8(place.lineOf)
  result.column = case place.columnOf
    of 0: onLeft
    of lineWidth - 1: onRight
    else: inMiddle

func notePlace*(habits: var Habits; place: Place) =
  ## He plays at this place of the formation once more.
  habits.places.note(place.toPastPlace)

func settleIn*(habits: var Habits; place: Place) =
  ## Let him have played in all of his last matches at a place of a formation.
  for noted in habits.places.mitems: noted = place.toPastPlace
