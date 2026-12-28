## Which managers of the database come into a new game, and how their clubs judge them.

import std/[options, sequtils]
import ../[games, name_book, random, swap_sorting, teams]
import ../competitions/leagues
import entries

const
  mostManagers = 380 ## of the computer, with as many leagues as the original can have
  managersPerLeague = 50 ## for each one more
  thisYear = 1997
  usualConfidence = 5000
  aYear = 12 ## months: nobody knows how long the others were there
  matchesToProve: array[bool, int] = [40, 5] ## of a new manager, for a club and for a country

type
  Boss* = object
    ## Somebody who comes into the game, and where he works.
    place*: int ## in the database
    nation*: ClubId
    favoriteClub*, club*, nationalTeam*: Option[ClubId]
    reputation: int

func findClub(index: NameIndex; name: string; unknownClub: ClubId): Option[ClubId] =
  let club = index.findTeam(name)
  if club != some(unknownClub): club else: none(ClubId)

func listBosses(entries: seq[ManagerEntry]; nations, clubs: NameIndex;
                unknownClub: ClubId): seq[Boss] =
  result = @[]
  for place, entry in entries:
    result.add Boss(place: place, nation: nations.findNation(entry.country),
                    favoriteClub: some(clubs.findTeam(entry.favoriteClub).get(unknownClub)),
                    club: clubs.findClub(entry.club, unknownClub),
                    nationalTeam: nations.findTeam(entry.nationalTeam),
                    reputation: entry.manager.reputation)

func isPlayed(game: Game; team: Option[ClubId]): bool = team.isSome and game.isPlayed(team.get)

func isWanted(game: Game; boss: Boss; round: range[1 .. 4]; random: var Random): bool =
  ## Each round takes some of those that the ones before have left.
  case round
  of 1:
    game.isPlayed(boss.nationalTeam) or
      boss.club.isSome and game.isPlayed(game.clubs[boss.club.get].nation)
  of 2: game.isPlayed(boss.nation) or game.isPlayed(boss.favoriteClub)
  of 3: boss.reputation > 100 + random.below(50)
  of 4: not random.isOneIn(2)

func chooseManagers*(entries: seq[ManagerEntry]; game: Game; nations, clubs: NameIndex;
                     unknownClub: ClubId; random: var Random): seq[Boss] =
  ## Those that come into the game, in the order of the database.
  let bosses = entries.listBosses(nations, clubs, unknownClub)
  let ranking = rankBySwapping(bosses.mapIt(Natural(it.reputation)))
  var isTaken = newSeq[bool](bosses.len)
  let wanted = mostManagers + managersPerLeague * max(0, game.countLeagues - leaguesInOriginal)
  var count = 0
  for round in 1 .. 4:
    for place in ranking:
      if count == wanted: break
      if game.isWanted(bosses[place], round, random) and not isTaken[place]:
        isTaken[place] = true
        inc count
  result = @[]
  for boss in bosses:
    if isTaken[boss.place]: result.add boss

func shareNames*(book: var NameBook; manager: var Manager; nation: ClubId) =
  manager.firstName = book.share(manager.firstName, firstNames, int(nation))
  manager.secondName = book.share(manager.secondName, familyNames, int(nation))

func takeIn*(entry: ManagerEntry; boss: Boss; game: Game): Manager =
  ## The manager as he comes into the game.
  result = entry.manager
  result.nation = some(boss.nation)
  result.favoriteClub = boss.favoriteClub
  result.club = boss.club
  if boss.club.isSome and game.clubs[boss.club.get].isUnder21: result.club = none(ClubId)
  result.nationalTeam = boss.nationalTeam

func hire*(team: var Club; id: ManagerId; entry: ManagerEntry; mixesUpDates = false) =
  ## Let a team have its manager. One who came this year has some matches before he is judged. The
  ## original looked for a club at the day when the manager took over a country, and the other way
  ## round.
  let isCountry = team.isNational
  let joined = if isCountry != mixesUpDates: entry.joinedNationalTeam else: entry.joinedClub
  let isNew = joined.isSome and joined.get.year == thisYear
  team.manager = some(id)
  team.monthsInCharge = if isNew: 0 else: aYear
  team.matchesToProve = if isNew: matchesToProve[isCountry] else: 0
  team.confidence = if entry.confidence in 1 .. mostConfidence: entry.confidence
                    else: usualConfidence

func findSelf*(manager: Manager; players: List[PlayerId, Player]): Option[PlayerId] =
  ## The player that a manager is too, if there is one of his name and country, and no other.
  result = none(PlayerId)
  for id, player in players:
    if player.nation == manager.nation and
        toCapitals(player.firstName) == toCapitals(manager.firstName) and
        toCapitals(player.secondName) == toCapitals(manager.secondName):
      if result.isSome: return none(PlayerId)
      result = some(id)

func employ*(game: var Game; id: ManagerId; entry: ManagerEntry; mixesUpDates: bool) =
  ## Let everybody know of a manager who came into the game.
  template manager: untyped = game.managers[id]
  let team = if manager.club.isSome: manager.club else: manager.nationalTeam
  if team.isSome: game.clubs[team.get].hire(id, entry, mixesUpDates)
  if entry.isPlaying:
    manager.player = manager.findSelf(game.players)
    if manager.player.isSome: game.players[manager.player.get].manager = some(id)
