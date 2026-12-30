## Players: what is known about each.

import std/options
import players/injuries
import calendar, lists

const
  placeCount* = 20 ## of the last matches of a player
  mostCondition* = 10000
  ownNumbers* = 256 ## `aging` and `schedule` are each one of so many, from 0
  oldestSchoolboy* = 18 ## a schoolboy who gets older than this looks for a club

type
  Position* = enum
    goalkeeper, sweeper, defender, anchor, midfielder, support, attacker
  Side* = enum
    rightSide, leftSide, center
  Fit* = range[0 .. 3]
    ## How well a place suits a player: 0 not at all, 1 if he can play there, 2 if it is his own.
  Attribute* = enum
    aggression, bigOccasion, character, consistency, creativity, determination, dirtiness,
    dribbling, flair, heading, influence, injuryProneness, adaptability, offTheBall, pace, passing,
    positioning, setPieces, shooting, stamina, strength, tackling, technique
  TransferStatus* = enum
    undecided, forSale, wantsToGo, forLoan, released, keptByClub
  CallUp* = enum
    ## Whether a player is with a team of his country now.
    notCalledUp, inNationalTeam, sentHomeInjured, inUnder21Team
  Bonus* = enum
    ## What a contract pays for besides the wage.
    winBonus, goalBonus, promotionBonus, domesticTrophyBonus, europeanTrophyBonus
  ReleaseClause* = enum
    ## When a contract lets a player go.
    bigClubRelease, relegationRelease, nonPromotionRelease, freeOnExpiry, managementRelease
  Contract* = object
    ## What binds a player to a club, or is to do so.
    wage*: float ## for a week
    joined*, ends*: Option[Date]
    bonuses*: set[Bonus]
    clauses*: set[ReleaseClause]
    isOver*: bool ## he may go without a fee
  Column* = enum
    ## Where across the pitch.
    onLeft, inMiddle, onRight
  PastPlace* = object
    ## Where somebody played in a match.
    line*: int8 ## 0 is the goal, and 6 the attack
    column*: Column
  LoanUse* = enum
    ## How well the club that has lent out a player could use him itself.
    unused, onBench, playing
    recalled ## not at all any more: he returns tomorrow
  BanKind* = enum
    ## Where a player is not allowed to play.
    domesticBan, europeanBan, internationalBan
  Ban* = object
    matches*: int ## that he still has to miss
    start*: Option[Date] ## none if it counts from the next match on
    isForPoints*, isForRedCard*: bool ## why he got it
    latest*: int ## how many matches were added last
    isOver*: bool ## he may play again, and his manager was not told yet
    isAnnounced*: bool
  PlayingRecord* = object
    ## What a player did in the matches of one kind, this season.
    games*, goals*, assists*: int
    ratingSum*: int
    bestMan*: int ## in how many games he was the man of the match
    yellowCards*, redCards*: int
    discipline*: int ## points, which nobody counts for his country
  Player* = object
    firstName*, secondName*: string
    nation*: Option[ClubId]
    caps*, goals*: int ## for his country
    callUp*: CallUp
    calledFor*: int ## the place that he was called up for; below 0 for any but the goal
    club*: Option[ClubId]
    manager*: Option[ManagerId] ## himself, if he is a manager too
    settled*: int ## from -100 to 100: how much he has played with his team lately
    born*: Date
    positions*: array[Position, Fit]
    sides*: array[Side, Fit]
    ability*, potential*, reputation*: int
    usualLevel*: int ## what he mostly shows of his ability
    level*: int ## what he shows now
    isMarked*: bool ## with a star, on the page of his team
    wage*: float ## for a week
    joined*: Option[Date] ## the day is 0 if only the month is known
    contractEnds*: Option[Date]
    bonuses*: set[Bonus]
    clauses*: set[ReleaseClause]
    dueClauses*: set[ReleaseClause] ## those whose time has come, after the last season
    isContractOver*: bool ## he may go without a fee
    hasExtended*: bool ## he has signed what his club offered him; nothing depends on it
    daysOutOfContract*: int ## since it was over
    offer*: Option[Contract] ## a new one that his club has offered him
    askingPrice*: float ## what his club wants for him; 0 lets it follow what he is worth
    isPriceFixed*: bool ## it does not follow what he is worth, until his contract is nearly over
    refusedOffer*: float ## the highest that his club has refused
    transferStatus*: TransferStatus
    suitors*: int ## how many clubs have him on their shortlist
    hasWorkPermit*: bool
    loanClub*: Option[ClubId] ## where he plays on loan, if `isOnLoan`
    isOnLoan*: bool
    loanUse*: LoanUse
    daysAfterLoan*: int ## counted down from 30 when one is over, though nothing depends on it
    fitness*: int ## of 100
    condition*: int ## of `mostCondition`
    injury*: Injury ## the last one, which counts as long as `daysInjured` is not 0
    daysInjured*: int ## so many more
    isInjuryKnown*: bool ## the doctors have found out what it is
    isHurtInMatch*: bool ## and not in training
    weakSpot*: Injury ## the one that he gets more often than others
    endsCareer*: bool ## he is too badly hurt to play another season
    bans*: array[BanKind, Ban]
    morale*: int
    attributes*: array[Attribute, int] ## from 1 to 20
    season*: PlayingRecord ## for his club
    domesticSeason*, europeanSeason*: PlayingRecord ## the parts of it
    nationalSeason*: PlayingRecord ## for his country
    form*, nationalForm*: int
    lastPlaces*: array[placeCount, PastPlace] ## of his last matches, only to look at
    isUnavailable*: bool ## for the team that is being chosen
    matchShirt*: int ## the number that he has in the match, or 0
    isMadeUp*: bool ## for a team that has too few, and not in the list of all players
    aging*: int ## a number of his own, which says how early he ages
    schedule*: int ## another one, for the days on which something is decided about him
    clubAdaptation*, nationalAdaptation*: int
      ## The personality of a team that he is used to. The less it is above that of his own team,
      ## the better he plays with it.

func `+`*(one, other: PlayingRecord): PlayingRecord =
  ## What a player did in the matches of both kinds.
  result = one
  for sum, number in fields(result, other): sum += number

func `-`*(all, part: PlayingRecord): PlayingRecord =
  ## What he did in all of these matches but some.
  result = all
  for rest, number in fields(result, part): rest -= number

func averageRating*(record: PlayingRecord): Option[int] =
  ## In hundredths; none without a game.
  if record.games > 0: some(100 * record.ratingSum div record.games) else: none(int)

func playsFor*(player: Player): ClubId = (if player.isOnLoan: player.loanClub else: player.club).get
  ## His club, or that where he is on loan.

func isGoalkeeper*(player: Player): bool = player.positions[goalkeeper] == 2
  ## Is the goal his own place? For others it is at best the last resort.

func canKeepGoal*(player: Player): bool = player.positions[goalkeeper] > 0

func age*(player: Player; today: Date): int =
  player.born.yearsUntil(today)
