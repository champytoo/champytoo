## Where the original keeps what a season leaves: records of clubs, awards, and deals.

import std/options
import ../sim/[games, lists]
import ../sim/clubs/club_records
import ../sim/competitions/awards
import ../sim/transfers/deals
import competition_layouts, layouts, records

# --- Club record layouts ---
# Where the original keeps what a club has to show for a season, and the best of all seasons. Both
# are blocks of the same form within the record of the club; the seasons before are in a file.
#
# Of the players who set records it keeps only the names, as numbers in its list of all names.

const
  seasonBookSize* = 0x153
  thisSeasonAt* = 0x313 ## in the record of a club
  allSeasonsAt* = 0x466

  firstYear = 1900
  cupsAt = 0xE
  cupSize = 3
  (runnersUpNumber, winnersNumber) = (101, 100) ## in place of a round
  crowdRecordsAt = [0xA4, 0xB0] ## the biggest and the smallest
  (winAt, defeatAt) = (0xC3, 0xCF)
  feats: array[SeasonFeat, int] = [0xDB, 0xE5, 0xFB, 0x105]
  bestAverageAt = 0xEF
  goalsInMatchAt = 0x10F
  (purchaseAt, saleAt) = (0x121, 0x13A)

  # Where the names of the holders are.
  featHolders: array[SeasonFeat, int] = [0xDD, 0xE7, 0xFD, 0x107]
  bestAverageHolder = 0xF3
  goalsInMatchHolder = 0x119

func year(record: Record; offset: int; T: typedesc[SomeInteger]; year: var int) =
  var short = year - firstYear
  record.number offset, T, short
  year = firstYear + short

func year(record: Record; offset: int; year: var Option[int]) =
  ## The same, where it can be missing.
  var short = year.get(firstYear) - firstYear
  record.number offset, int16, short
  year = if short == 0: none(int) else: some(firstYear + short)

func names(record: Record; offset: int; names: var HolderNames) =
  record.number offset, int32, names.first
  record.number offset + 4, int32, names.second

func place(record: Record; offset: int; occasion: var Occasion) =
  ## The competition and its round.
  var number = int(occasion.competition)
  record.number offset, int8, number
  occasion.competition = CompetitionId(number)
  record.number offset + 1, int8, occasion.round

func day(record: Record; start: int; occasion: var Occasion) =
  record.number start, int8, occasion.day
  record.number start + 1, int8, occasion.month

func exchange(record: Record; start: int; crowd: var CrowdRecord) =
  record.day start, crowd.occasion
  record.year start + 2, int16, crowd.occasion.season
  record.place start + 4, crowd.occasion
  record.link start + 6, crowd.occasion.opponent
  record.number start + 8, int32, crowd.crowd

func exchange*(record: Record; crowds: var Crowds) =
  record.exchange crowdRecordsAt[0], crowds.biggest
  record.exchange crowdRecordsAt[1], crowds.smallest
  record.year 0xBC, int16, crowds.season
  record.number 0xBE, uint8, crowds.matches
  record.number 0xBF, int32, crowds.sum

func exchange(record: Record; start: int; goals: var MatchRecord) =
  record.day start, goals.occasion
  record.year start + 2, uint8, goals.occasion.season
  record.place start + 3, goals.occasion
  record.number start + 5, int8, goals.goals
  record.link start + 6, goals.occasion.opponent
  record.link start + 8, goals.ground
  record.names goalsInMatchHolder, goals.names

func exchange*(record: Record; records: var ClubRecords) =
  record.exchange records.crowds
  for feat, best in records.seasons.mpairs:
    record.year feats[feat], uint8, best.season
    record.number feats[feat] + 1, int8, best.number
    record.names featHolders[feat], best.names
  record.year bestAverageAt, uint8, records.bestAverage.season
  record.number bestAverageAt + 1, int8, records.bestAverage.games
  record.number bestAverageAt + 2, int16, records.bestAverage.ratingSum
  record.names bestAverageHolder, records.bestAverage.names
  record.exchange goalsInMatchAt, records.goalsInMatch

func exchange(record: Record; league: var LeagueFinish) =
  record.year 0, league.season
  var division = int(league.division)
  record.number 2, int8, division
  league.division = CompetitionId(division)
  record.number 3, int8, league.position
  record.number 4, int8, league.played
  record.number 5, int8, league.won
  record.number 6, int8, league.drawn
  record.number 7, int8, league.lost
  record.number 8, int16, league.goalsFor
  record.number 0xA, int16, league.goalsAgainst
  record.number 0xC, int16, league.points

func findEnding(record: Record; offset: int): CupEnding =
  var number: int
  record.number offset, int8, number
  case number
  of 0: noEnding
  of runnersUpNumber: runnersUp
  of winnersNumber: winners
  else: lastRound

func exchange(record: Record; start: int; cup: var CupFinish) =
  let ending = if record.isWriting: cup.ending else: record.findEnding(start + 2)
  var finish = CupFinish(season: cup.season, ending: ending)
  record.year start, finish.season
  case ending
  of noEnding, runnersUp, winners:
    var number = case ending
                 of winners: winnersNumber
                 of runnersUp: runnersUpNumber
                 of noEnding, lastRound: 0
    record.number start + 2, int8, number
  of lastRound:
    if record.isWriting: finish.round = cup.round
    record.exchangeStage start + 2, finish.round
  cup = finish

func exchange(record: Record; start: int; score: var ScoreRecord) =
  record.day start, score.occasion
  record.year start + 2, int16, score.occasion.season
  record.place start + 4, score.occasion
  record.number start + 6, int8, score.goalsFor
  record.number start + 7, int8, score.goalsAgainst
  record.link start + 8, score.occasion.opponent
  record.link start + 10, score.ground

func exchange*(record: Record; book: var SeasonBook) =
  ## All of a block.
  record.exchange book.league
  for i in 0 ..< mostInOriginal: record.exchange cupsAt + cupSize * i, book.cups[i]
  record.exchange book.records
  record.exchange winAt, book.biggestWin
  record.exchange defeatAt, book.biggestDefeat
  record.exchange book.dearestPurchase, purchaseAt
  record.exchange book.dearestSale, saleAt

# --- Award layouts ---
# Where the original keeps the awards of seasons and months.
#
# Of the people who won them it has only the names, as numbers in its list of all names.

type WinnerPlace* = object
  ## Where in the awards of a season somebody is who won one.
  firstName*, secondName*, club*: int

const
  annualAwardsSize* = 0x685
  seasonPlace* = 0 ## counted from 1900, and 0 if there were no awards
  europeanPlace* = WinnerPlace(firstName: 0x1, secondName: 0x5, club: 0x9)
  playersAt: array[PlayerAward, int] = [0xD, 0x9D, 0x12D] ## for each country the first names, then
                                        ## all the other names, then the clubs
  namesOfAward = 0x30
  divisionsAt = 0x1BD
  divisionSize = 0x19
  fairPlayAt = 0x66D
  divisionsOfCountry = 4 ## there is room for so many
  countriesOfMonth = 12
  awardsOfMonth = 4 * divisionsOfCountry * countriesOfMonth

func numberOf(country: Country): int = awardOrder.find(country)

func placeOf(country: Country; division: int): int =
  divisionsAt + divisionSize * (divisionsOfCountry * country.numberOf + division)

func playerPlace*(country: Country; award: PlayerAward): WinnerPlace =
  let first = playersAt[award] + 4 * country.numberOf
  WinnerPlace(firstName: first, secondName: first + namesOfAward, club: first + 2 * namesOfAward)

func goalsPlace*(country: Country; division: int): int = country.placeOf(division)
  ## Where the goals of the top scorer are.

func scorerPlace*(country: Country; division: int): WinnerPlace =
  let start = country.placeOf(division)
  WinnerPlace(firstName: start + 1, secondName: start + 5, club: start + 9)

func managerPlace*(country: Country; division: int): WinnerPlace =
  let start = country.placeOf(division)
  WinnerPlace(firstName: start + 13, secondName: start + 17, club: start + 21)

func fairPlayPlace*(country: Country): int = fairPlayAt + 2 * country.numberOf

func monthlyPlace*(month: int; country: Country; division: int): int =
  ## Where the manager of a month is, and 2 bytes further his club.
  (month - 1) * awardsOfMonth + 4 * (divisionsOfCountry * country.numberOf + division)

# --- Deal layouts ---
# Where the original keeps what in its records of deals about players.

const
  bidsAt = 0x7
  bidSize = 0xA5
  exchangesAt = 0x10 ## in a bid
  exchangeSize = 0x27

func exchangeLength[T](record: Record; offset: int; items: var seq[T]) =
  ## How many items a list has. Those that a record has room for beyond them stay as they are.
  var count = items.len
  record.number offset, uint8, count
  items.setLen(count)

func exchangeContract(record: Record; start: int; contract: var Option[Contract]) =
  ## The last one that was here, until there is a new one: nothing tells whether it counts yet.
  if record.isWriting and contract.isNone: return
  var fields = contract.get(Contract())
  record.exchange fields, start
  contract = some(fields)

func exchange(record: Record; start: int; exchange: var Exchange) =
  record.link start, exchange.player
  record.link start + 0x2, exchange.replaces
  record.amount start + 0x4, exchange.worth
  record.exchangeContract start + 0xC, exchange.contract

func exchange(record: Record; start: int; bid: var Bid) =
  record.link start, bid.club
  record.date start + 0x2, bid.date
  record.choice start + 0x5, bid.kind
  record.amount start + 0x6, bid.value
  record.flag start + 0xE, bid.isForced
  record.exchangeLength start + 0xF, bid.exchanges
  for i, exchange in bid.exchanges.mpairs:
    record.exchange start + exchangesAt + i * exchangeSize, exchange
  record.link start + 0x85, bid.replaces
  record.number start + 0x87, uint8, bid.eleven
  record.choice start + 0x88, bid.answer
  record.choice start + 0x89, bid.state
  record.exchangeContract start + 0x8A, bid.contract

func exchange*(record: Record; deal: var Deal) =
  record.link 0x0, deal.player
  var stage = ord(deal.stage) + 1
  record.number 0x2, uint8, stage
  deal.stage = meaning(stage - 1, DealStage)
  for stage, wait in deal.waits.mpairs: record.number 0x3 + ord(stage), int8, wait
  record.flag 0x6, deal.isUrgent
  record.exchangeLength 0x340, deal.bids
  for i, bid in deal.bids.mpairs: record.exchange bidsAt + i * bidSize, bid
