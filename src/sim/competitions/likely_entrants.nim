## Which club of a country comes into a competition if nobody plays out who has earned it.

import ../[games, random]

type EntrantSearch* = object
  nation*: ClubId ## whose clubs are meant
  continent*: Option[Continent] ## instead of this, whose countries are
  below*: Option[CompetitionId] ## only among the clubs that belong there
  taken*: seq[ClubId] ## these are in a competition already that they cannot be in too
  banned*: Option[ClubId]
  luck*: int ## how much chance has to say, against how good the clubs are
  place*: Option[int] ## that the club had in its league, if the season before the game counts

func isCandidate(club: Club; id: ClubId; search: EntrantSearch): bool =
  let isFromThere = if search.continent.isSome: club.continent == search.continent
                    else: club.nation == some(search.nation)
  isFromThere and not club.isUnder21 and some(id) != search.banned and
    (search.below.isNone or club.division == search.below)

func score(club: Club; luck: int; random: var Random): int =
  let most = luck + (if random.isOneIn(3): 3 else: 2)
  random.below(most) + club.standing div 10

func findByPlace(game: Game; search: EntrantSearch): Option[ClubId] =
  ## The best club that had the place. The original has no room for how good the very best clubs
  ## are, and takes them for the worst.
  const (tooGood, room) = (128, 256)
  var best: int
  result = none(ClubId)
  for id, club in game.clubs:
    if not club.isCandidate(id, search) or id in search.taken or
        club.lastPosition != search.place.get: continue
    let score = if club.standing < tooGood: club.standing else: club.standing - room
    if result.isNone or score > best: (result, best) = (some(id), score)

func findEntrant*(game: Game; search: EntrantSearch; random: var Random): Option[ClubId] =
  ## One of the best clubs. None if all are taken.
  result = none(ClubId)
  if search.place.isSome:
    result = game.findByPlace(search)
    if result.isSome: return
  var best: int
  for id, club in game.clubs:
    if not club.isCandidate(id, search): continue
    let score = club.score(search.luck, random) # those who are taken try their luck too
    if id notin search.taken and (result.isNone or score > best):
      (result, best) = (some(id), score)
