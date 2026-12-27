## What a match leaves, in the original's memory: the records of clubs, and of each player what is
## not read with him.

import std/options
import ../io/[club_record_layouts, records]
import ../sim/[after_match, club_records, contests, eligibility, reactions, season_books,
    season_counts, teams]
import computer, guest_memory, layout, live_game, match_names

const
  pastSeasonsAt* = 0xA433C8'u32.listed
  pastSeasonCount* = 14
  eligibilitiesAt = 0x8D'u32 ## in a player's record, a byte for each competition
  expectedPlacesAt = 0xA6'u32 ## in a club's, the same
  (nationAt, clubAt, loanClubAt, isOnLoanAt) = (0x8'u32, 0xF'u32, 0xBF'u32, 0xC2'u32)

func openBook(memory: GuestMemory; club: ClubId; isWriting: bool; start = thisSeasonAt): Record =
  openRecord(memory.place(club.placeOf.address + uint32(start), seasonBookSize), seasonBookSize,
             isWriting)

func readBook*(memory: GuestMemory; club: ClubId): ClubRecords =
  ## The records of a club in this season.
  memory.openBook(club, isWriting = false).exchange(result)

func readSeason*(memory: GuestMemory; club: ClubId): SeasonBook =
  ## All that a club has to show for this season so far.
  memory.openBook(club, isWriting = false).exchange(result)

func readBest*(memory: GuestMemory; club: ClubId): SeasonBook =
  ## The same for all seasons.
  memory.openBook(club, isWriting = false, allSeasonsAt).exchange(result)

func readPastSeasons*(memory: GuestMemory): seq[SeasonBook] =
  ## The seasons before this one, from the last one back, of the club whose were loaded last.
  for number in 0 ..< pastSeasonCount:
    var book: SeasonBook
    let place = memory.place(pastSeasonsAt + uint32(number * seasonBookSize), seasonBookSize)
    openRecord(place, seasonBookSize, isWriting = false).exchange(book)
    result.add book

proc closeSeason*(memory: GuestMemory; club: ClubId) =
  ## Put this season before the others of a club, whose were loaded last, and begin a new one.
  let place = club.placeOf.address + uint32(thisSeasonAt)
  let past = memory.readBytes(pastSeasonsAt, pastSeasonCount * seasonBookSize)
  memory.writeBytes(pastSeasonsAt, memory.readBytes(place, seasonBookSize) & past)
  memory.writeBytes(place, newString(seasonBookSize))

proc writeBest*(memory: GuestMemory; club: ClubId; best: SeasonBook) =
  var fields = best
  memory.openBook(club, isWriting = true, allSeasonsAt).exchange(fields)

proc writeHolder(computer: Computer; club: ClubId; offset: int; holder: Holder) =
  ## Note the names of somebody who has just set a record.
  if holder.isNone: return
  let start = club.placeOf.address + uint32(thisSeasonAt + offset)
  let names = computer.findNameNumbers(holder.get)
  computer.memory.write(start, names.first)
  computer.memory.write(start + 4, names.family)

proc writeBook*(computer: Computer; club: ClubId; book: ClubRecords) =
  ## Store the records of a club after a match.
  var fields = book
  computer.memory.openBook(club, isWriting = true).exchange(fields)
  for feat, best in book.seasons: computer.writeHolder(club, featHolders[feat], best.holder)
  computer.writeHolder(club, bestAverageHolder, book.bestAverage.holder)
  computer.writeHolder(club, goalsInMatchHolder, book.goalsInMatch.holder)

func readCrowds*(memory: GuestMemory; club: ClubId): Crowds =
  memory.openBook(club, isWriting = false).exchange(result)

proc writeCrowds*(memory: GuestMemory; club: ClubId; crowds: Crowds) =
  var fields = crowds
  memory.openBook(club, isWriting = true).exchange(fields)

func placeOfEligibility(player: PlayerId; competition: CompetitionId): Address =
  player.placeOf.address + eligibilitiesAt + uint32(competition)

func placeOfEligibility(player: PlayerId; contest: Contest): Address =
  player.placeOfEligibility(contest.match.competition.get)

func readEligibility*(memory: GuestMemory; player: PlayerId;
                      competition: CompetitionId): Eligibility =
  ## Whether a player may play in a competition.
  Eligibility(memory.read(player.placeOfEligibility(competition), uint8))

func readExpectedPlace*(memory: GuestMemory; club: ClubId; competition: CompetitionId): int =
  ## The place that the board of a club expects in a competition, from 1.
  int(memory.read(club.placeOf.address + expectedPlacesAt + uint32(competition), int8))

func isEntered*(memory: GuestMemory; player: PlayerId; competition: CompetitionId): bool =
  ## Has a player to do with a competition this season?
  memory.read(player.placeOfEligibility(competition), uint8) != 0

func readBackgrounds*(memory: GuestMemory; contest: Contest): Backgrounds =
  ## What is behind everybody who has played.
  for side in MatchSide:
    for shirt in 1 .. contest.lastShirt:
      let performance = contest.findPerformance(side, shirt)
      if performance.isNone: continue
      let player = performance.get.player
      result[side][shirt] = Background(
        habits: memory.readHabits(player),
        eligibility: Eligibility(memory.read(player.placeOfEligibility(contest), uint8)))

proc writeBackgrounds*(memory: GuestMemory; contest: Contest; backgrounds: Backgrounds) =
  for side in MatchSide:
    for shirt in 1 .. contest.lastShirt:
      let performance = contest.findPerformance(side, shirt)
      if performance.isNone: continue
      let player = performance.get.player
      memory.writeHabits(player, backgrounds[side][shirt].habits)
      memory.write(player.placeOfEligibility(contest),
                   uint8(ord(backgrounds[side][shirt].eligibility)))

func listMembers*(memory: GuestMemory; contest: Contest; side: MatchSide): seq[PlayerId] =
  ## Everybody who can play for a team: for a club those who are not lent out, for a country all of
  ## its people. Nobody belongs to a team of players under 21 alone.
  let team = contest.team(side).club.get
  let isNational = contest.game.isNational(team)
  for number in 0 ..< memory.countPlayers:
    let start = PlayerId(number).placeOf.address
    let place = if isNational: nationAt
                elif memory.read(start + isOnLoanAt, uint8) != 0: loanClubAt
                else: clubAt
    if memory.read(start + place, int16) == int16(team): result.add PlayerId(number)
