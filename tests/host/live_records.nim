## What a match and the end of a season leave in the memory of the running original: the records of
## clubs, and of each player what is not read with him.

import std/options
import io/[club_record_layouts, records]
import original_saves/[addresses, original_memory, season_reader]
import sim/[after_match, club_records, contests, eligibility, reactions, season_books,
            season_counts, teams]
import live_game
export season_reader

const
  pastSeasonsAt* = 0xA433C8'u32.listed
  (nationAt, clubAt, loanClubAt, isOnLoanAt) = (0x8'u32, 0xF'u32, 0xBF'u32, 0xC2'u32)

func readBook*(memory: OriginalMemory; club: ClubId): ClubRecords =
  ## The records of a club in this season.
  memory.openBook(club, isWriting = false).exchange(result)

proc writeSeason*(memory: OriginalMemory; club: ClubId; season: SeasonBook) =
  var fields = season
  memory.openBook(club, isWriting = true).exchange(fields)

func readPastSeasons*(memory: OriginalMemory): seq[SeasonBook] =
  ## The seasons before this one, from the last one back, of the club whose were loaded last.
  result = @[]
  for number in 0 ..< pastSeasonCount:
    var book: SeasonBook
    let place = memory.place(pastSeasonsAt + uint32(number * seasonBookSize), seasonBookSize)
    openRecord(place, seasonBookSize, isWriting = false).exchange(book)
    result.add book

proc closeSeason*(memory: OriginalMemory; club: ClubId) =
  ## Put this season before the others of a club, whose were loaded last, and begin a new one.
  let place = club.placeOf.address + uint32(thisSeasonAt)
  let past = memory.readBytes(pastSeasonsAt, pastSeasonCount * seasonBookSize)
  memory.writeBytes(pastSeasonsAt, memory.readBytes(place, seasonBookSize) & past)
  memory.writeBytes(place, newString(seasonBookSize))

proc writeBest*(memory: OriginalMemory; club: ClubId; best: SeasonBook) =
  var fields = best
  memory.openBook(club, isWriting = true, allSeasonsAt).exchange(fields)

proc writeBook*(memory: OriginalMemory; club: ClubId; book: ClubRecords) =
  ## Store the records of a club after a match, but not the names of those who have just set one.
  var fields = book
  memory.openBook(club, isWriting = true).exchange(fields)

func readCrowds*(memory: OriginalMemory; club: ClubId): Crowds =
  memory.openBook(club, isWriting = false).exchange(result)

proc writeCrowds*(memory: OriginalMemory; club: ClubId; crowds: Crowds) =
  var fields = crowds
  memory.openBook(club, isWriting = true).exchange(fields)

func placeOfEligibility(player: PlayerId; contest: Contest): Address =
  player.placeOfEligibility(contest.match.competition.get)

func isEntered*(memory: OriginalMemory; player: PlayerId; competition: CompetitionId): bool =
  ## Has a player to do with a competition this season?
  memory.read(player.placeOfEligibility(competition), uint8) != 0

func readBackgrounds*(memory: OriginalMemory; contest: Contest): Backgrounds =
  ## What is behind everybody who has played.
  result = default(Backgrounds)
  for side in MatchSide:
    for shirt in 1 .. contest.lastShirt:
      let performance = contest.findPerformance(side, shirt)
      if performance.isNone: continue
      let player = performance.get.player
      result[side][shirt] = Background(
        habits: memory.readHabits(player),
        eligibility: Eligibility(memory.read(player.placeOfEligibility(contest), uint8)))

proc writeBackgrounds*(memory: OriginalMemory; contest: Contest; backgrounds: Backgrounds) =
  for side in MatchSide:
    for shirt in 1 .. contest.lastShirt:
      let performance = contest.findPerformance(side, shirt)
      if performance.isNone: continue
      let player = performance.get.player
      memory.writeHabits(player, backgrounds[side][shirt].habits)
      memory.write(player.placeOfEligibility(contest),
                   uint8(ord(backgrounds[side][shirt].eligibility)))

func listMembers*(memory: OriginalMemory; contest: Contest; side: MatchSide): seq[PlayerId] =
  ## Everybody who can play for a team: for a club those who are not lent out, for a country all of
  ## its people. Nobody belongs to a team of players under 21 alone.
  let team = contest.team(side).club.get
  let isNational = contest.game.isNational(team)
  result = @[]
  for number in 0 ..< memory.countPlayers:
    let start = PlayerId(number).placeOf.address
    let place = if isNational: nationAt
                elif memory.read(start + isOnLoanAt, uint8) != 0: loanClubAt
                else: clubAt
    if memory.read(start + place, int16) == int16(team): result.add PlayerId(number)
