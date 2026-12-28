## Which players a search finds, and in which order.
##
## Some of it depends on what others think: what a player is worth, whether he would come, what a
## scout says of him. The search asks them in between, see `play/transfers/player_finder.nim`.

import ../[games, teams]
import ../players/skills
import search_criteria
export search_criteria

type
  Advice* = enum
    ## Of a scout who is not against a player.
    recommended, highlyRecommended
  Standing* = enum
    ## How a team and a player that it may want stand.
    ordinary
    outOfReach ## the team cannot have him
    hasBid ## the team has made an offer

const
  ages: array[WantedAge, Slice[int]] = [0 .. 200, 15 .. 19, 15 .. 24, 20 .. 29, 25 .. 29, 30 .. 200]
  wrongAges: array[WantedAge, Slice[int]] = [
    0 .. 200, 15 .. 21, 19 .. 25, 20 .. 30, 25 .. 32, 30 .. 200] ## that the original finds
  highestValues*: array[WantedValue, float] = [Inf, 0, 25e3, 5e4, 1e5, 2.5e5, 5e5, 1e6, 2e6, 5e6]
  own = 2 ## how well a position or a side of his own suits a player
  neededGames = 3 ## for an average rating: one of so many matches of his club

func homeOf*(game: Game; team: ClubId): Option[ClubId] =
  ## The country of a team, which can be a national team itself.
  if game.isNational(team): some(team) else: game.clubs[team].nation

func baseOf*(game: Game; player: Player): Option[ClubId] =
  ## The country where a player plays. One without a club is where he is from.
  let club = player.club.get
  if club in game.standIns: player.nation else: game.clubs[club].nation

func regionOf(game: Game; nation: Option[ClubId]): Option[int] =
  ## The part of the world that a country belongs to.
  if nation.isSome: some(game.clubs[nation.get].region) else: none(int)

func hasStatus(player: Player; wanted: WantedStatus; season: int): bool =
  ## Can he be had in this way?
  case wanted
  of anyStatus: true
  of listedForSale: player.transferStatus in {forSale, wantsToGo}
  of listedForLoan: player.transferStatus == forLoan
  of freeTransfer: player.transferStatus == released
  of outOfContract: player.isContractOver and player.transferStatus != released
  of lastSeason:
    player.isContractOver or
      player.contractEnds.isSome and player.contractEnds.get.year == season + 1

func hasPosition(player: Player; wanted: WantedPosition): bool =
  ## Is this his own part of the pitch?
  func isOwn(places: varargs[Position]): bool =
    for place in places:
      if player.positions[place] >= own: return true
    false
  case wanted
  of anyPosition: true
  of goalkeepers: isOwn(goalkeeper)
  of defenders: isOwn(sweeper, defender)
  of midfielders: isOwn(midfielder, anchor)
  of attackers:
    player.positions[midfielder] <= player.positions[attacker] and isOwn(support, attacker)

func hasSide(player: Player; wanted: WantedSide): bool =
  ## Is this his own side?
  case wanted
  of anySide: true
  of centralSide: player.sides[center] >= own
  of rightSided: player.sides[rightSide] >= own
  of leftSided: player.sides[leftSide] >= own

func isWanted*(game: Game; player: Player; criteria: Criteria; keepsWrongAges: bool): bool =
  ## Does he fit in what can be read in a list of players?
  let age = player.age(game.today.get)
  player.hasStatus(criteria.status, game.season) and player.hasPosition(criteria.position) and
    player.hasSide(criteria.side) and
    age in (if keepsWrongAges: wrongAges else: ages)[criteria.age]

func isFrom*(game: Game; team: ClubId; player: Player; place: WantedPlace): bool =
  ## Is he where the team looks for players? A scout looks anywhere, but only clubs have some.
  let home = game.homeOf(team)
  let base = game.baseOf(player)
  case place
  of basedAtHome: base == home
  of fromEuropeanUnion: game.clubs[player.nation.get].isInEuropeanUnion
  of basedAbroad, interestedAbroad: base != home
  of homePlayersAbroad:
    game.regionOf(home) != game.regionOf(base) and
      game.regionOf(home) == game.regionOf(player.nation)
  of anywhere: true
  of homePlayers: player.nation == home
  of firstLeagueScout .. worldScout: not game.isNational(team)

func hasSkills*(player: Player; age: int; wanted: SkillLimits): bool =
  ## Is each of his skills between the least and the most that is wanted?
  for attribute in searchedSkills:
    let level = player.skill(attribute, age)
    if max(leastSkill, level) < wanted[attribute][least] or level > wanted[attribute][most]:
      return false
  true

func clubSeason*(player: Player): PlayingRecord = player.domesticSeason + player.europeanSeason
  ## What he did for his club this season, but for friendly matches.

func measure*(game: Game; player: Player; order: SearchOrder; value: float): float =
  ## The number by which the list is sorted. A rating counts only after enough games.
  let season = player.clubSeason
  case order
  of byValue: value
  of byRating:
    let needed = game.clubs[player.club.get].matchesPlayed div neededGames
    if season.games >= needed: float(season.averageRating.get(0)) else: 0.0
  of byForm: float(player.form)
  of byGoals: float(season.goals)
  of byAssists: float(season.assists)
  of byCaps: float(player.caps)
