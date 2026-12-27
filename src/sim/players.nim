## Players: what is known about each.

import std/options
import calendar, injuries, lists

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
    notForSale, forSale, wantsToGo, forLoan, released, expiring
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
  LoanUse* = enum
    ## How far the club that has a player on loan uses him.
    unused, onBench, playing
    recalled ## not at all any more: he returns tomorrow
  PlayingRecord* = object
    ## What a player did in the matches of one kind, this season.
    games*, goals*, assists*: int
    ratingSum*: int
    bestMan*: int ## in how many games he was the man of the match
  Player* = object
    firstName*, secondName*: string
    nation*: Option[ClubId]
    caps*, goals*: int ## for his country
    club*: Option[ClubId]
    manager*: Option[ManagerId] ## himself, if he is a manager too
    settled*: int ## of 100: how much he has played with his team
    born*: Date
    positions*: array[Position, Fit]
    sides*: array[Side, Fit]
    ability*, potential*, reputation*: int
    usualLevel*: int ## what he mostly shows of his ability
    isMarked*: bool ## with a star, on the page of his team
    wage*: float ## for a week
    joined*: Option[Date]
    contractEnds*: Option[Date]
    bonuses*: set[Bonus]
    clauses*: set[ReleaseClause]
    isContractOver*: bool ## he may go without a fee
    offer*: Option[Contract] ## a new one that his club has offered him
    askingPrice*: float ## what his club wants for him; 0 lets it follow what he is worth
    refusedOffer*: float ## the highest one that his club has turned down
    isPriceFixed*: bool ## the asking price was chosen lately, so it does not change yet
    transferStatus*: TransferStatus
    hasWorkPermit*: bool
    loanClub*: Option[ClubId] ## where he plays on loan, if `isOnLoan`
    isOnLoan*: bool
    loanUse*: LoanUse
    fitness*: int ## of 100
    condition*: int ## of 10000
    injury*: Injury ## the last one, which counts as long as `daysInjured` is not 0
    daysInjured*: int
    morale*: int
    attributes*: array[Attribute, int] ## from 1 to 20
    season*: PlayingRecord ## for his club
    leagueSeason*, cupSeason*: PlayingRecord ## the parts of it, where nobody counts the best man
    nationalSeason*: PlayingRecord ## for his country
    discipline*: int ## points
    form*, nationalForm*: int
    isUnavailable*: bool ## for the team that is being chosen
    matchShirt*: int ## the number that he has in the match, or 0
    isMadeUp*: bool ## for a team that has too few, and not in the list of all players
    aging*: int ## a number of his own, which says how early he ages

func `+`*(one, other: PlayingRecord): PlayingRecord =
  ## What a player did in the matches of both kinds.
  PlayingRecord(games: one.games + other.games, goals: one.goals + other.goals,
                assists: one.assists + other.assists, ratingSum: one.ratingSum + other.ratingSum,
                bestMan: one.bestMan + other.bestMan)

func averageRating*(record: PlayingRecord): Option[int] =
  ## In hundredths; none without a game.
  if record.games > 0: some(100 * record.ratingSum div record.games) else: none(int)

func age*(player: Player; today: Date): int =
  player.born.yearsUntil(today)
