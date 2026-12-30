## Clubs and national teams. A country is the same as its national team.

import std/options
import calendar, lists

const
  mostSquadPlayers* = 35 ## in a squad, with those who are there on loan or come up in between
  fullSquad* = 32 ## players: a club that has so many gets no more
  shirtCount* = 16
  scoutCount* = 5
  shortlistSize* = 16
  personalities* = 256 ## a team, a manager and a scout each have one of so many, a number from 0
  (purePassing*, passingStyle*, directStyle*, longBallStyle*) = (0, 1, 2, 3)
    ## Styles of play. Nobody can choose the first one. The original gives it to all national teams
    ## of the database that pass, but the computer lets them play as with the second one.

type
  Continent* = enum
    africa, asia, northAmerica, europe, oceania, southAmerica
    defunct ## not a continent: the team no longer exists
  Shirt* = object
    ## One of the numbers in a team, from 1 to 16; the first eleven play.
    wearer*: Option[PlayerId]
    place*: int ## where on the pitch he is, see `formations.nim`
    run*: int ## where he runs to from there
  Scout* = object
    skill*: int
    personality*: int ## makes his mistakes his own
  Colors* = object
    ## Of a team's shirts and pages, as places in the palette.
    text*, background*: int
  ShortlistPlace* = object
    ## Somebody whom a club may want.
    player*: Option[PlayerId]
    insteadOf*: Option[PlayerId] ## one of its own, whose place he would take
    importance*: int ## 1 if he would play, 2 as a substitute or for later
  Account* = enum
    ## What the money of a month came from and went to.
    seasonTickets, gateReceipts
    unusedAccount ## the game never counts it
    prizeMoney ## also of television
    playerSales, otherIncome, playerWages, playerBonuses, playerPurchases, otherCosts
  Accounts* = array[Account, float]
  FeeRecord* = object
    ## The dearest transfer so far, of a club, a country or the world.
    date*: Option[Date]
    firstName*, secondName*: int ## of the player, as places in the lists of names
    otherClub*: Option[ClubId] ## that he left; if it is about a sale, that he went to
    newClub*: Option[ClubId] ## only known of those of a country or the world
    fee*: float
    tribunals*: int ## 1 if one set the fee
    exchanges*: int ## how many players were a part of the price
  Form* = array[5, int]
    ## What the latest matches were worth, the last one first. Below 0 they are not played yet: it
    ## is what was expected of the club at the beginning.
  MatchPhase* = enum
    ## How far today's match is.
    noMatch, beforeMatch, duringMatch
  LeaguePlace* = object
    ## Where a club is in the table of a division.
    season*: int ## the year it began in, or `noYear`
    division*: CompetitionId
    place*: int
  Club* = object
    shortName*, longName*: string
    englishShortName*, englishLongName*: string
    town*, ground*: string
    nationality*: string ## of its people, for a country
    nation*: Option[ClubId] ## none for a country
    continent*: Option[Continent] ## only for a country
    region*, developed*: int
    x*, y*: int ## on the map
    isInEuropeanUnion*: bool
    manager*: Option[ManagerId]
    lastManager*: Option[ManagerId] ## before this one, or before nobody
    monthsInCharge*: int ## how long this one has been there, up to 120
    daysVacant*: int ## how long nobody has been there, up to 3
    homeColors*, awayColors*: Colors
    reputation*, blend*: int
    extraReputation*: int ## added to it, and mostly 0
    leagueStandard*: int
    formation*, style*: int
    bidInterval*: int
      ## of a country: how many days go by before a club there bids again. 0 if nobody may change
      ## clubs now, and 1 on the last day before that.
    isReserveTeam*, isUnder21*: bool
    capacity*, seats*, following*: int
    cash*: float ## at the beginning of the month
    wageLimit*: float ## the most that it pays a player for a week
    accounts*: Accounts ## since the beginning of the month
    lastMonth*, thisSeason*, lastSeason*: Accounts ## for the page about its finances
    ticketHolders*: int ## fans who have paid for the whole season
    confidence*: int ## of the board in its manager, up to 10000
    pastConfidence*: int ## the same at the beginning of the season
    matchesToProve*: int ## that a new manager has before the board judges him
    trust*: int ## the confidence that he began with, which counts for less with each of those
    division*, lastDivision*: Option[CompetitionId]
    lastPosition*: int
    newest*: LeaguePlace ## where it is now, or was when its division played last
    reserves*: Option[ClubId]
    europeanPoints*: int ## a fifth of those of the five years before
    homeForm*, awayForm*: Form ## its last matches at home, or on neutral ground, and elsewhere
    recentForm*: int ## how much its last ten matches moved it, from 0 to 100
    matchesPlayed*: int ## this season
    cancelledFriendlies*: int ## which makes other clubs careful
    lastWish*: int ## what the computer last wanted from a match, see `selection.nim`
    squad*: array[mostSquadPlayers, Option[PlayerId]] ## in the order last shown
    squadSize*: int
    missing*: int ## how many players withdrew from a national squad and are not replaced yet
    squadQuality*: int ## worked out from its players
    borrowed*: int ## how many players it has on loan
    borrowedThisSeason*: int
    shirts*: array[1 .. shirtCount, Shirt]
    currentFormation*: int ## the one last chosen, from 0
    currentStyle*: int ## from `passingStyle` on
    captain*: int ## the number on his shirt, as for the others who have a duty
    isCaptainChosen*: bool
    corners*, penalties*, freeKicks*: int
    nextPenalties*: array[4, int] ## who takes one when the others have
    matchPhase*: MatchPhase
    shortlist*: array[shortlistSize, ShortlistPlace]
    scouts*: array[scoutCount, Scout]
    transferRecord*: float ## the dearest purchase, from long before the game too
    dearestPurchase*, dearestSale*: FeeRecord ## since the game began; of a country, by its clubs
    personality*: int ## some habits depend on it, and how well a player fits in

const
  mostConfidence* = 10000
  # What a match is worth for the form.
  (winForm*, scoreDrawForm*, goallessForm*, lossForm*) = (10, 5, 4, 0)

func changeConfidence*(club: var Club; change: int) =
  ## Let the board trust its manager more, or less.
  club.confidence = clamp(club.confidence + change, 1, mostConfidence)

func loseConfidence*(club: var Club; loss: int) =
  ## The board trusts its manager less, also in what it remembers.
  club.changeConfidence(-loss)
  club.pastConfidence = (club.pastConfidence + club.confidence) div 2

func isTransferWindowOpen*(country: Club): bool = country.bidInterval > 0
  ## May players change clubs there now?

func isLastTransferDay*(country: Club): bool = country.bidInterval == 1

func standing*(club: Club; lowest = 1; highest = 200): int =
  ## How good and well known a club is, as a number to compare with players.
  clamp(club.squadQuality div 2 + 5 * (club.reputation + club.extraReputation), lowest, highest)
