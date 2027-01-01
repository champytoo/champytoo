## The search for players: what to look for, who is found, and in which order.

import ../[games, lists, teams]
import ../players/skills

# --- Search criteria ---
# What somebody can look for in a search for players.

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
  SearchPreset* = object
    ## A search that the player has kept under a name, for all games.
    name*: string
    criteria*: Criteria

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
  answer = answer.turned(step)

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

func usedFrom*(criteria: Criteria; usualPlace: WantedPlace): Criteria =
  ## The same criteria for somebody who usually looks at this place. If nobody has chosen another
  ## one than was usual, that is where they look.
  result = criteria
  result.usualPlace = usualPlace
  if criteria.isUsual(placeQuestion): result.place = usualPlace

# --- Search ---
# Which players a search finds, and in which order.
#
# Some of it depends on what others think: what a player is worth, whether he would come, what a
# scout says of him. The search asks them in between, see `play/transfers/search.nim`.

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
  let home = game.countryOf(team)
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
