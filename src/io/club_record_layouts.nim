## Where the original keeps the records of a club, within the record of the club itself.
##
## Of the players who set them it keeps only the names, as numbers in its list of all names.

import ../sim/[club_records, lists]
import records

const
  firstYear = 1900
  crowdRecordsAt = [0x3B7, 0x3C3] ## the biggest and the smallest
  feats: array[SeasonFeat, int] = [0x3EE, 0x3F8, 0x40E, 0x418]
  bestAverageAt = 0x402
  goalsInMatchAt = 0x422

  # Where the names of the holders are.
  featHolders*: array[SeasonFeat, int] = [0x3F0, 0x3FA, 0x410, 0x41A]
  bestAverageHolder* = 0x406
  goalsInMatchHolder* = 0x42C

func year(record: Record; offset: int; T: typedesc[SomeInteger]; year: var int) =
  var short = year - firstYear
  record.number offset, T, short
  year = firstYear + short

func place(record: Record; offset: int; occasion: var Occasion) =
  ## The competition and its round.
  var number = int(occasion.competition)
  record.number offset, int8, number
  occasion.competition = CompetitionId(number)
  record.number offset + 1, int8, occasion.round

func exchange(record: Record; start: int; crowd: var CrowdRecord) =
  record.number start, int8, crowd.occasion.day
  record.number start + 1, int8, crowd.occasion.month
  record.year start + 2, int16, crowd.occasion.season
  record.place start + 4, crowd.occasion
  record.link start + 6, crowd.occasion.opponent
  record.number start + 8, int32, crowd.crowd

func exchange*(record: Record; crowds: var Crowds) =
  record.exchange crowdRecordsAt[0], crowds.biggest
  record.exchange crowdRecordsAt[1], crowds.smallest
  record.year 0x3CF, int16, crowds.season
  record.number 0x3D1, uint8, crowds.matches
  record.number 0x3D2, int32, crowds.sum

func exchange(record: Record; start: int; goals: var MatchRecord) =
  record.number start, int8, goals.occasion.day
  record.number start + 1, int8, goals.occasion.month
  record.year start + 2, uint8, goals.occasion.season
  record.place start + 3, goals.occasion
  record.number start + 5, int8, goals.goals
  record.link start + 6, goals.occasion.opponent
  record.link start + 8, goals.ground

func exchange*(record: Record; records: var ClubRecords) =
  ## All but who holds them.
  record.exchange records.crowds
  for feat, best in records.seasons.mpairs:
    record.year feats[feat], uint8, best.season
    record.number feats[feat] + 1, int8, best.number
  record.year bestAverageAt, uint8, records.bestAverage.season
  record.number bestAverageAt + 1, int8, records.bestAverage.games
  record.number bestAverageAt + 2, int16, records.bestAverage.ratingSum
  record.exchange goalsInMatchAt, records.goalsInMatch
