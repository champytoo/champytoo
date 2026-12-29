## The past in the original's memory: seasons, awards, careers, and reports of matches.

import std/[options, sequtils]
import ../io/[bytes, club_layouts, records, season_layouts, texts]
import ../sim/[calendar, clubs, games, lists]
import ../sim/clubs/club_records
import ../sim/competitions/awards
import ../sim/managers/career_notes
import ../sim/matches/[contests, matches, permits]
import ../sim/players/careers
import ../sim/teams/lineups
import ../sim/transfers/transfers
import ../ui/names
import fixture_reader, game_reader, original_memory, stored_games

# --- Award reader ---
# The awards of seasons and months in the original's memory.

const
  awardsAt = 0xA3B62C'u32.listed ## those of this season
  pastAwardsAt = 0xA3BCD4'u32.listed
  pastSeasonCount* = 14 ## that there is room for, here and in what is kept about clubs
  monthlyAwardsAt* = 0x10E070'u32.listed
  nobody = -1
  firstYear* = 1900

func readName(memory: OriginalMemory; place: Address): string =
  ## Only the lower half of the number means something, as in `match_names.nim`.
  memory.readText(memory.readNameText(int(memory.read(place, uint16)))).decode

func readWinner(memory: OriginalMemory; start: Address; place: WinnerPlace): Winner =
  Winner(firstName: memory.readName(start + uint32(place.firstName)),
         secondName: memory.readName(start + uint32(place.secondName)),
         club: ClubId(memory.read(start + uint32(place.club), int32)))

func readAwards(memory: OriginalMemory; start: Address; country: Country;
                divisions: int): CountryAwards =
  for award, winner in result.players.mpairs:
    winner = memory.readWinner(start, playerPlace(country, award))
  for division in 0 ..< divisions:
    result.divisions.add DivisionAwards(
      manager: memory.readWinner(start, managerPlace(country, division)),
      topScorer: memory.readWinner(start, scorerPlace(country, division)),
      goals: int(memory.read(start + uint32(goalsPlace(country, division)), int8)))
  result.fairPlay = ClubId(memory.read(start + uint32(fairPlayPlace(country)), int16))

func readAnnualAwards*(memory: OriginalMemory; game: Game): seq[AnnualAwards] =
  ## The awards of this season and of those before, the latest first, in the countries whose leagues
  ## are played.
  result = @[]
  for yearsAgo in 0 .. pastSeasonCount:
    let start = if yearsAgo == 0: awardsAt
                else: pastAwardsAt + uint32((yearsAgo - 1) * annualAwardsSize)
    let year = int(memory.read(start + uint32(seasonPlace), uint8))
    var awards = AnnualAwards(season: if year == 0: none(int) else: some(firstYear + year))
    awards.european = memory.readWinner(start, europeanPlace)
    for country in game.listPlayed:
      awards.countries[country] =
        memory.readAwards(start, country, game.leagues[country].divisions.len)
    result.add awards

func readMonthlyAwards*(memory: OriginalMemory; game: Game): MonthlyAwards =
  ## The managers of the month, in the countries whose leagues are played.
  result = default(MonthlyAwards)
  for month, countries in result.mpairs:
    for country in game.listPlayed:
      for division in 0 ..< game.leagues[country].divisions.len:
        let place = monthlyAwardsAt + uint32(monthlyPlace(month, country, division))
        let manager = memory.read(place, int16)
        countries[country].add(
          if manager <= nobody: none(MonthlyAward)
          else: some(MonthlyAward(manager: ManagerId(manager),
                                  club: ClubId(memory.read(place + 2, int16)))))

# --- Career note reader ---
# What the original has noted about a manager. Names in a note are numbers in its book of names.
#
# Each manager has room for the same number of notes, the latest first. A note is about a team, and
# what its numbers mean depends on its kind.

const
  mostNotes* = 500
  noteSize* = 0x57
  careerSize* = mostNotes * noteSize
  # Where things are in a note: when it was made, and then its numbers.
  (kindAt*, seasonAt*, dayAt*, monthAt*, yearAt*, numbersAt*) = (2, 3, 4, 5, 6, 7)
  numberSize* = 8
  numberCounts*: array[CareerEvent, int] = [2, 1, 1, 2, 2, 1, 9, 1, 1, 7, 7, 7, 7, 1, 1, 1, 1]

func optional[Id: AnyId](number: int; T: typedesc[Id]): Option[Id] =
  if number >= 0: some(Id(number)) else: none(Id)

func readDeal(memory: OriginalMemory; numbers: seq[float]): Deal =
  ## The names of the player are kept by their numbers.
  func name(number: float): string = memory.readText(memory.readNameText(int(number))).decode
  Deal(firstName: numbers[0].name, secondName: numbers[1].name, club: ClubId(int(numbers[2])),
       arrival: Arrival(kind: int(numbers[3]).meaning(TransferKind), fee: numbers[4],
                        isByTribunal: numbers[5] != 0, exchanges: int(numbers[6])))

func readNote(memory: OriginalMemory; note: string): CareerNote =
  template part(place: int): int = int(note.read(place, uint8))
  result = CareerNote(team: optional(int(note.read(0, int16)), ClubId), season: part(seasonAt),
                      date: Date(day: part(dayAt), month: part(monthAt),
                                 year: firstYear + part(yearAt)),
                      event: part(kindAt).meaning(CareerEvent))
  var numbers: seq[float]
  for i in 0 ..< numberCounts[result.event]:
    numbers.add note.read(numbersAt + i * numberSize, float64)
  case result.event
  of tookOver: result.competition = optional(int(numbers[1]), CompetitionId)
  of reachedRound, leftCup, finishedLeague:
    result.competition = some(CompetitionId(int(numbers[0])))
    result.number = int(numbers[1])
  of wonCompetition, wasPromoted, wasRelegated, managerOfTheMonth, managerOfTheYear:
    result.competition = some(CompetitionId(int(numbers[0])))
  of soldPlayer, signedPlayer: result.deal = memory.readDeal(numbers)
  of earnedPoints: result.number = int(numbers[0])
  of resigned, dismissed, unusedEvent, secondUnusedEvent, thirdUnusedEvent: discard

func readNotes*(memory: OriginalMemory; career: string): seq[CareerNote] =
  ## All that is known about a manager, the latest first.
  result = @[]
  for start in countup(0, careerSize - noteSize, noteSize):
    if career.read(start + seasonAt, uint8) != 0:
      result.add memory.readNote(career[start ..< start + noteSize])

# --- Season reader ---
# What matches leave in the original's memory: the seasons of clubs, and where players may play.

const
  eligibilitiesAt = 0x8D'u32 ## in a player's record, a byte for each competition
  expectedPlacesAt* = 0xA6'u32 ## in a club's, the same

func openBook*(memory: OriginalMemory; club: ClubId; isWriting: bool;
               start = thisSeasonAt): Record =
  openRecord(memory.place(club.placeOf.address + uint32(start), seasonBookSize), seasonBookSize,
             isWriting)

func readSeason*(memory: OriginalMemory; club: ClubId): SeasonBook =
  ## All that a club has to show for this season so far.
  memory.openBook(club, isWriting = false).exchange(result)

func readBest*(memory: OriginalMemory; club: ClubId): SeasonBook =
  ## The same for all seasons.
  memory.openBook(club, isWriting = false, allSeasonsAt).exchange(result)

func placeOfEligibility(player: PlayerId; competition: CompetitionId): Address =
  player.placeOf.address + eligibilitiesAt + uint32(competition)

func readEligibility*(memory: OriginalMemory; player: PlayerId;
                      competition: CompetitionId): Eligibility =
  ## Whether a player may play in a competition.
  memory.read(player.placeOfEligibility(competition), uint8).meaning(Eligibility)

func readExpectedPlace*(memory: OriginalMemory; club: ClubId; competition: CompetitionId): int =
  ## The place that the board of a club expects in a competition, from 1.
  int(memory.read(club.placeOf.address + expectedPlacesAt + uint32(competition), int8))

# --- Match reports ---
# A match as its report tells of it, out of the original's memory.

func readName(memory: OriginalMemory; number: int32): string =
  ## A name by its number, of which only the lower half counts.
  let number = int(number) and 0xFFFF
  if number < int(memory.read(nameCount, uint32)): memory.readText(memory.readNameText(number))
  else: ""

func isSame(memory: OriginalMemory; player: PlayerId; first, second: string): bool =
  ## Is it still the player with these names? His record may belong to somebody else by now.
  let (firstAt, secondAt) = memory.nameAddresses(player)
  memory.readText(firstAt) == first and memory.readText(secondAt) == second

func readReportedName(memory: OriginalMemory; side: MatchSide; shirt: int;
                      wearer: Option[PlayerId]): ReportedName =
  let (firstNumber, familyNumber) = memory.readNameNumbers(side, shirt)
  let (first, second) = (memory.readName(firstNumber), memory.readName(familyNumber))
  result = ReportedName(firstName: first.decode, secondName: second.decode)
  if wearer.isSome and memory.isSame(wearer.get, first, second): result.player = wearer

func nameOccasion(memory: OriginalMemory; match: Match): string =
  ## The competition and the round of a match, in short.
  let id = match.competition.get
  var game: Game
  game.competitions.items.setLen(int(id) + 1)
  game.competitions[id] = memory.readCompetition(id)
  game.nameRound(id, match.round, shortForm)

func readReport*(memory: OriginalMemory): MatchReport =
  ## The match that is remembered now.
  result.match = memory.readMatch
  for side, team in result.match.teams:
    for shirt, appearance in team.appearances:
      if appearance.wearer.isSome:
        result.names[side][shirt] =
          memory.readReportedName(side, shirt, appearance.wearer)
  result.occasion = memory.nameOccasion(result.match)

# --- History reader ---
# The past of everybody and the reports of matches, all of them out of the original's files.

const careerSeasonSize = 24

func readCareers*(histories: Histories; players: int): seq[Career] =
  ## The career of each player. Behind its end all is 0, but a season can be without a year.
  result = @[]
  for player in 0 ..< players:
    let bytes = histories[playerHistories].item(playerHistories, player)
    var career: Career
    for number in 0 ..< mostSeasons:
      let season = bytes[number * careerSeasonSize ..< (number + 1) * careerSeasonSize]
      if season.allIt(it == '\0'): break
      career.add CareerSeason()
      season.readFields(career[^1])
    result.add career

func readPastSeasons*(histories: Histories; clubs, count: int): seq[seq[SeasonBook]] =
  ## The last seasons of each club before this one, the latest first.
  result = @[]
  for club in 0 ..< clubs:
    let bytes = histories[clubHistories].item(clubHistories, club)
    var books = newSeq[SeasonBook](min(count, pastSeasonCount))
    for number, book in books.mpairs:
      bytes[number * seasonBookSize ..< (number + 1) * seasonBookSize].readFields(book)
    result.add books

func withoutRest(report: MatchReport; lastShirt: int): MatchReport =
  ## The original's file does not have what is only of use during the match. Behind the last shirt
  ## it seems to say that the first of all players wore one.
  result = report
  for side, team in result.match.teams.mpairs:
    for shirt in lastShirt + 1 .. shirtCount:
      team.appearances[shirt].wearer = none(PlayerId)
      result.names[side][shirt] = ReportedName()
    for appearance in team.appearances.mitems: (appearance.ownLevel, appearance.level) = (0, 0)
  result.match.minute = 0
  result.match.period = firstHalf
  result.match.injuryTime = 0

proc readReports*(memory: OriginalMemory; histories: Histories): seq[MatchReport] =
  ## The reports of this season, of which the first has the number 1. To be read, each has to be in
  ## the place of the match that is played.
  let kept = memory.keepMatch
  result = @[]
  for number in 1 .. memory.countReports:
    memory.bringBack(KeptMatch(histories[matchFacts].item(matchFacts, number - 1)))
    let report = memory.readReport
    let lastShirt = lineupSize +
      memory.readCompetition(report.match.competition.get).substitutes
    result.add report.withoutRest(lastShirt)
  memory.bringBack(kept)
