## Which players of the database come into a new game: those that matter most where leagues are
## played, up to a number that depends on the leagues, or everybody.

import std/[options, sequtils]
import ../[bugs, games, lists, name_book, random, teams]
import ../competitions/competition_ranks
import entries

const
  playersPerLeague: array[Country, int] = [4950, 2475, 2475, 2475, 2475, 2475, 2475, 2475, 2475]
  fewestPlayers = 5000
  mostPlayers = 9900 ## with as many leagues as the original can have
  known = 1 .. 200 ## an ability or a reputation; other numbers say that nobody knows
  leastPromise = 120 ## what somebody is taken for whose potential is not known
  greatBritain = 3 ## as a region of the world

type
  Newcomer = object
    ## Somebody who comes into the game.
    place*: int ## in the database
    nation*, club*: ClubId
  Candidate = object
    nation, club: ClubId
    worth: int ## how much he matters
    isCapped, isKeeper: bool
    isTaken: bool
  Intake = object
    ## How many are taken so far.
    total: int
    ofNation, ofClub, keepersOfClub: seq[int]
    isPlayed: seq[bool] ## for each team, whether it or its division is

func judge(player: Player; nation, club: ClubId; game: Game): int =
  ## How much a player matters. Of an unknown one it is told by his club, or by his country, unless
  ## these are unknown too.
  result = if player.reputation in known: (player.ability + player.reputation) div 2
           else: player.ability
  if player.potential < 0: result = max(result, leastPromise)
  if result notin known:
    result = 10 * max(0, game.clubs[if game.isReal(club): club else: nation].reputation)

func listCandidates(entries: seq[PlayerEntry]; game: Game; nations, clubs: NameIndex;
                    unknownClub: ClubId): seq[Candidate] =
  result = @[]
  for entry in entries:
    let nation = nations.findNation(entry.country)
    let club = clubs.findTeam(entry.club).get(unknownClub)
    result.add Candidate(nation: nation, club: club,
                         worth: entry.player.judge(nation, club, game),
                         isCapped: entry.player.caps > 0,
                         isKeeper: entry.player.canKeepGoal)

func countWanted(game: Game): int =
  ## With more leagues than the original can have, more players are needed too.
  if allPlayers in game.choices: return int.high
  for country, league in game.leagues:
    if league.isPlayed: result += playersPerLeague[country]
  result = max(result, fewestPlayers)
  if game.countLeagues <= leaguesInOriginal: result = min(result, mostPlayers)

func countFrom(intake: Intake; nation: ClubId): int =
  ## How many from a country are taken. The original counts in one byte, so that after 127 it
  ## goes on at -128: large countries get another share, again and again.
  wrapByte(intake.ofNation[int(nation)])

func isKnownAbroad(game: Game; candidate: Candidate; intake: Intake): bool =
  ## Is he worth having although nothing is played where he is from? A few of each country are.
  const (goodReputation, goodWorth, few) = (15, 110, 30)
  template club: untyped = game.clubs[candidate.club]
  template country: untyped = game.clubs[club.nation.get]
  club.nation.isSome and (country.continent == some(europe) and club.reputation >= goodReputation or
                          country.region == greatBritain and candidate.worth > goodWorth) or
    intake.countFrom(candidate.nation) < few

func isWanted(game: Game; candidate: Candidate; round: range[1 .. 4]; intake: Intake;
              random: var Random): bool =
  ## Each round takes some of those that the ones before have left.
  const (keepers, poor, great, sharePerReputation) = (2, 60, 120, 15)
  let isFromHere = intake.isPlayed[int(candidate.nation)]
  case round
  of 1:
    isFromHere and (candidate.isCapped or
                    candidate.isKeeper and intake.keepersOfClub[int(candidate.club)] < keepers)
  of 2:
    isFromHere and not (some(candidate.club) == game.freeTransfer and candidate.worth <= poor) or
      intake.isPlayed[int(candidate.club)] or candidate.isCapped and candidate.worth > great
  of 3:
    let share = sharePerReputation * game.clubs[candidate.nation].reputation
    (isFromHere or intake.countFrom(candidate.nation) < share) and
      game.isKnownAbroad(candidate, intake)
  of 4: allPlayers in game.choices or not random.isOneIn(2)

func hasRoom(game: Game; club: ClubId; intake: Intake): bool =
  ## Good clubs have more players.
  const least = 28
  let division = game.clubs[club].division
  let standard = if division.isSome: game.competitions[division.get].standard else: 0
  intake.ofClub[int(club)] < clamp(game.clubs[club].reputation + standard + 1, least, fullSquad)

func take(intake: var Intake; candidate: var Candidate; game: Game) =
  ## Let somebody in. If his club has too many, he plays no more, but stays known.
  if game.isReal(candidate.club):
    if game.hasRoom(candidate.club, intake):
      inc intake.ofClub[int(candidate.club)]
      if candidate.isKeeper: inc intake.keepersOfClub[int(candidate.club)]
    else: candidate.club = game.retired.get
  if game.isReal(candidate.nation): inc intake.ofNation[int(candidate.nation)]
  candidate.isTaken = true
  inc intake.total

func choosePlayers*(entries: seq[PlayerEntry]; game: Game; nations, clubs: NameIndex;
                    unknownClub: ClubId; random: var Random): seq[Newcomer] =
  ## Those that come into the game, in the order of the database.
  let count = game.clubs.len
  var intake = Intake(ofNation: newSeq[int](count), ofClub: newSeq[int](count),
                      keepersOfClub: newSeq[int](count))
  for id in game.clubs.ids: intake.isPlayed.add game.isPlayed(id)
  var candidates = entries.listCandidates(game, nations, clubs, unknownClub)
  let ranking = rankBySwapping(candidates.mapIt(Natural(it.worth)))
  let wanted = countWanted(game)
  for round in 1 .. 4:
    for place in ranking:
      if intake.total == wanted: break
      if game.isWanted(candidates[place], round, intake, random) and
          not candidates[place].isTaken and some(candidates[place].club) != game.retired:
        intake.take(candidates[place], game)
  result = @[]
  for place, candidate in candidates:
    if candidate.isTaken:
      result.add Newcomer(place: place, nation: candidate.nation, club: candidate.club)

func shareNames*(book: var NameBook; player: var Player; nation: ClubId) =
  player.firstName = book.share(player.firstName, firstNames, int(nation))
  player.secondName = book.share(player.secondName, familyNames, int(nation))

func onSomeDay(month: Option[Month]; day: int): Option[Date] =
  if month.isSome: some(Date(year: month.get.year, month: month.get.month, day: day))
  else: none(Date)

func takeIn*(entry: PlayerEntry; newcomer: Newcomer; random: var Random): Player =
  ## The player as he comes into the game. Of the days in his contract only the months are known.
  result = entry.player
  result.nation = some(newcomer.nation)
  result.club = some(newcomer.club)
  result.joined = entry.joined.onSomeDay(random.below(29) + 1)
  result.contractEnds = entry.contractEnds.onSomeDay(random.below(15) + 1)

func joinSquad*(club: var Club; id: PlayerId) =
  ## Put a new player behind the others, as long as there is room.
  if club.squadSize >= fullSquad: return
  club.squad[club.squadSize] = some(id)
  inc club.squadSize
