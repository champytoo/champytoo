## The draw of a cup: who is in it, in which order, and who meets whom.

import std/[options, sequtils]
import ../[bugs, clubs, games, lists, random]
import rounds

# --- Likely entrants ---
# Which club of a country comes into a competition if nobody plays out who has earned it.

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
  var best: int
  result = none(ClubId)
  for id, club in game.clubs:
    if not club.isCandidate(id, search) or id in search.taken or
        club.lastPosition != search.place.get: continue
    let score = wrapByte(club.standing)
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

# --- Pots ---
# Drawing one team after the other out of a pot.

func drawOne*(teams: openArray[ClubId]; drawn: var seq[ClubId]; random: var Random;
              pot: openArray[ClubId]): ClubId =
  ## Draw a team that was not drawn yet and is in a pot, which means trying until it is one.
  doAssert teams.anyIt(it notin drawn and it in pot), "nobody is left who could be drawn"
  while true:
    result = teams[random.below(teams.len)]
    if result notin drawn and result in pot: break
  drawn.add result

func drawOne*(teams: openArray[ClubId]; drawn: var seq[ClubId]; random: var Random): ClubId =
  ## Draw a team that was not drawn yet.
  teams.drawOne(drawn, random, pot = teams)

func findPot*(teams, drawn: openArray[ClubId]; seeds: openArray[Seed]; level: int): seq[ClubId] =
  ## The teams of a level of seeds who are left, or those who are no seeds: at level 0, or if none
  ## of the level is left.
  let named = seeds.mapIt(it.team)
  if level > 0:
    for team in teams:
      if team notin drawn and team in seeds.seedsOf(level): result.add team
  if result.len == 0:
    for team in teams:
      if team notin named: result.add team

func drawOrder*(teams: openArray[ClubId]; random: var Random): seq[ClubId] =
  ## All teams in an order that chance decides.
  result = @[]
  for _ in teams: discard teams.drawOne(result, random)

# --- Ties ---
# Who meets whom.

type
  Contender* = object
    ## A team in a draw. If its last match has to be replayed, it may still be the other one.
    team*, other*: Option[ClubId]
  Tie* = object
    home*, away*: Contender
    isArranged*: bool ## is its match in the calendar, or was it played?
  Rank* = Option[tuple[division, line: int]]
    ## Where a club is in the leagues, the best division first. None if it is in none of them.

func isKnown(contender: Contender): bool = contender.team.isSome and contender.other.isNone

func isReady*(tie: Tie): bool =
  ## Can its match be arranged?
  not tie.isArranged and tie.home.isKnown and tie.away.isKnown

func keepDrawn*(tie: Tie): Contender =
  ## Who plays on after a tie: the winner, who is at home then, or one of both.
  Contender(team: tie.home.team, other: tie.away.team)

func settle*(tie: var Tie; winner, loser: ClubId) =
  ## A match is over. If these two have met in the tie, or if one side of it still waited for them,
  ## only the winner is left there.
  func areThese(one, other: Option[ClubId]): bool =
    (one, other) in [(some(winner), some(loser)), (some(loser), some(winner))]
  if areThese(tie.home.team, tie.away.team):
    tie.home.team = some(winner)
    tie.away.team = none(ClubId)
  if areThese(tie.home.team, tie.home.other): tie.home = Contender(team: some(winner))
  if areThese(tie.away.team, tie.away.other): tie.away = Contender(team: some(winner))

func placeLastSeason(game: Game; club: Club; division: CompetitionId): int =
  ## Where a club was in its division. Who came down is before all others, who came up behind them.
  const (cameDown, cameUp) = (-1, 100)
  if club.lastDivision == some(division): return club.lastPosition
  if club.lastDivision.isNone: return cameDown
  let last = club.lastDivision.get
  for (country, playoffs) in [(netherlands, dutchPlayoffs), (belgium, belgianPlayoffs)]:
    if club.nation == some(game.leagues[country].nations[0]) and last == game.famous[playoffs]:
      return cameUp
  if int(last) > int(division): cameUp else: cameDown

func orderByLastSeason*(game: Game; clubs: seq[ClubId]; division: CompetitionId): seq[ClubId] =
  ## The clubs of a division in the order in which a cup counts them.
  var places: seq[tuple[club: ClubId; place: int]]
  for club in clubs: places.add (club, game.placeLastSeason(game.clubs[club], division))
  places.sortBySwapping(proc (one, other: tuple[club: ClubId; place: int]): bool =
    one.place < other.place)
  result = @[]
  for entry in places: result.add entry.club

func isBetter(one, other: Rank): bool =
  one.isSome and (other.isNone or one.get < other.get)

func drawTies*(contenders: seq[Contender]; random: var Random): seq[Tie] =
  ## Draw everybody, always the home team first. Who is left alone has no match.
  var teams, drawn: seq[ClubId]
  for contender in contenders: teams.add contender.team.get
  result = @[]
  for _ in 1 .. teams.len div 2:
    let home = teams.drawOne(drawn, random)
    let away = teams.drawOne(drawn, random)
    result.add Tie(home: contenders[teams.find(home)], away: contenders[teams.find(away)])

func drawWithSeeds*(contenders: seq[Contender]; seeds: seq[ClubId]; seededTies: int;
                    random: var Random): seq[Tie] =
  ## Draw everybody. In the first ties, one of the two is a seed and the other is not, for as long
  ## as there are seeds left.
  var teams, seeded, others, drawn: seq[ClubId]
  for contender in contenders:
    let team = contender.team.get
    teams.add team
    if team in seeds: seeded.add team else: others.add team
  result = @[]
  for i in 0 ..< teams.len div 2:
    let isSeeded = i < seededTies
    let hasSeeds = isSeeded and seeded.anyIt(it notin drawn)
    let one = teams.drawOne(drawn, random, if hasSeeds: seeded else: teams)
    let other = teams.drawOne(drawn, random, if isSeeded: others else: teams)
    result.add Tie(home: contenders[teams.find(one)], away: contenders[teams.find(other)])
    if random.below(2) == 0: swap(result[^1].home, result[^1].away)

func drawApart(contenders: seq[Contender]; seeds: seq[Seed]; seededTies: int;
               random: var Random): seq[Tie] =
  ## Draw everybody. In the first ties one of the two is a seed as long as there are some left, and
  ## the other is none. Chance puts the first one at home or away before it draws the other.
  let teams = contenders.mapIt(it.team.get)
  var drawn: seq[ClubId]
  result = @[]
  for i in 0 ..< teams.len div 2:
    template pot(level: int): seq[ClubId] =
      if i < seededTies: teams.findPot(drawn, seeds, level) else: teams
    let one = teams.drawOne(drawn, random, pot(1))
    let isAway = random.below(2) == 1
    let other = teams.drawOne(drawn, random, pot(0))
    result.add Tie(home: contenders[teams.find(one)], away: contenders[teams.find(other)])
    if isAway: swap(result[^1].home, result[^1].away)

func drawSeedsApart*(contenders: seq[Contender]; seeds: seq[Seed]; random: var Random): seq[Tie] =
  ## Draw everybody, but keep the seeds apart in eight ties.
  const seededTies = 8
  contenders.drawApart(seeds, seededTies, random)

func drawFreely*(contenders: seq[Contender]; random: var Random): seq[Tie] =
  ## The same without any seeds.
  contenders.drawApart(@[], 0, random)

func drawRegional*(contenders: seq[Contender]; half: seq[ClubId]; random: var Random): seq[Tie] =
  ## Draw everybody, and those of one half of the country against each other first.
  let teams = contenders.mapIt(it.team.get)
  var drawn: seq[ClubId]
  result = @[]
  for i in 0 ..< teams.len div 2:
    let pot = if i < teams.len div 4: half else: teams
    let home = teams.drawOne(drawn, random, pot)
    let away = teams.drawOne(drawn, random, pot)
    result.add Tie(home: contenders[teams.find(home)], away: contenders[teams.find(away)])

func pairInOrder*(contenders: seq[Contender]): seq[Tie] =
  ## Each plays the one after it.
  result = @[]
  for i in 0 ..< contenders.len div 2:
    result.add Tie(home: contenders[2 * i], away: contenders[2 * i + 1])

func pairInOrder*(contenders: seq[Contender]; random: var Random): seq[Tie] =
  ## The same, but chance decides who of them is at home.
  result = contenders.pairInOrder
  for tie in result.mitems:
    if random.below(2) == 0: swap(tie.home, tie.away)

func letLowerPlayAtHome*(tie: var Tie; home, away: Rank) =
  if home.isBetter(away): swap(tie.home, tie.away)
