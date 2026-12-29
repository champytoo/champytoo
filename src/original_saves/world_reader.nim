## All of a game, read out of the original's memory and the files with the past.

import std/[algorithm, options]
import ../sim/[games, random]
import ../sim/managers/job_market
import ../sim/teams/squads
import ../world/worlds
import competition_reader, fixture_reader, game_reader, history_reader, original_memory, sentences,
       stored_games

export JobAnswer

# --- Job reader ---
# What the original keeps about the jobs of managers besides the records of teams and people.

const
  answersAt = 2'u32 ## in the record of a person: two bytes for each team

func placeOf*(person: HumanId; team: ClubId; answer: JobAnswer): Address =
  person.placeOf.address + answersAt + Address(2 * int(team) + ord(answer))

func listPeople*(memory: OriginalMemory; team: ClubId; answer: JobAnswer): seq[HumanId] =
  ## Who has given this answer.
  result = @[]
  for id in memory.listHumans:
    if memory.read(id.placeOf(team, answer), uint8) != 0: result.add id

# --- Random reader ---
# The original's generator of random numbers, from which the comparisons with it draw too.

const stateAt* = 0xF6ED8'u32.listed

func readRandom*(memory: OriginalMemory): Random =
  ## The generator as it is now.
  Random(state: memory.read(stateAt, uint32))

# --- World reader ---
# All of a game, read out of the original's memory and the files with the past.

const
  pointsAt = 0x81'u32 ## in a club: what it won in Europe this year, and then in those before
  longestPhoto = 12 ## letters in the name of a file
  nobody = ClubId(0) ## The first club is no real one, and stands where nothing was written yet.
  waitsForPlayerAt = 0xA44961'u32.listed
  lateEntrantsAt = 0xA44972'u32.listed

func readCalendar(memory: OriginalMemory): Calendar =
  result = Calendar()
  for date in memory.listMatchDays:
    for fixture in memory.readFixtures(date): result.add fixture
  for month, days in result.days.mpairs:
    for day, page in days.mpairs:
      for division in 0 ..< mostInOriginal:
        page.uses[division] =
          memory.readLeagueUse(Date(month: month, day: day), CompetitionId(division))

func cut(photo: string): string = photo[0 ..< min(photo.len, longestPhoto)]
  ## The name alone: after a long one the original's record has no room for the end of the text.

func readCampaign(memory: OriginalMemory; id: CompetitionId; competition: Competition): Campaign =
  let rewards = memory.readRewards(id)
  result = Campaign(entrants: memory.readEntrants(id), draw: memory.readDraw(id),
                    entered: memory.countEntered(id), seeds: memory.readKnownSeeds(id),
                    finals: memory.readFinals(id), photo: rewards.photo.cut,
                    pointMoney: rewards.perPoint, winnerMoney: rewards.forWinner)
  for team in memory.readLosers(id):
    if int(team) > int(nobody): result.losers.add team
  for final in result.finals.mitems:
    if final.host == some(nobody): final.host = none(ClubId)
  for group in 0 ..< competition.groups: result.tables.add memory.readTable(id, group)

func readClubAnnals(memory: OriginalMemory; id: ClubId; past: seq[SeasonBook]): ClubAnnals =
  result = ClubAnnals(season: memory.readSeason(id).toPage, best: memory.readBest(id).toPage)
  for book in past: result.past.add book.toPage
  result.leaveToClub
  for division in 0 ..< mostInOriginal:
    result.expectedPlaces[division] = memory.readExpectedPlace(id, CompetitionId(division))
  for year, points in result.europeanPoints.mpairs:
    points = int(memory.read(id.placeOf.address + pointsAt + uint32(4 * year), int32))
  result.europeanSeasons = memory.readSeasons(id)

func readPlayerAnnals(memory: OriginalMemory; id: PlayerId; career: Career): PlayerAnnals =
  result = PlayerAnnals(habits: memory.readHabits(id), career: career)
  for competition in 0 ..< mostInOriginal:
    result.eligibilities[competition] = memory.readEligibility(id, CompetitionId(competition))

func readDesks(memory: OriginalMemory; game: Game): List[HumanId, Desk] =
  result.items.setLen(game.humans.len)
  for team in game.clubs.ids:
    for person in memory.listPeople(team, applied): result[person].applications.add team
    for person in memory.listPeople(team, refused): result[person].refusals.add team

func readTrophies(memory: OriginalMemory; game: Game): Trophies =
  result.months = memory.readMonthlyAwards(game)
  for countries in result.months.mitems:
    for divisions in countries.mitems:
      for award in divisions.mitems:
        if award.isSome and award.get.club == nobody: award = none(MonthlyAward)
  for awards in memory.readAnnualAwards(game):
    if awards.season.isSome: result.seasons.add awards

func listHostGrounds(memory: OriginalMemory): seq[ClubId] =
  result = @[]
  for ground in memory.readHostGrounds:
    if ground != nobody: result.add ground

proc readPast(memory: OriginalMemory; histories: Histories; world: World) =
  let pastSeasons = histories.readPastSeasons(clubs = world.game.clubs.len,
                                              count = max(0, world.game.seasonsBegun - 1))
  for id in world.game.clubs.ids:
    world.clubAnnals.add memory.readClubAnnals(id, pastSeasons[int(id)])
  let careers = histories.readCareers(players = world.game.players.len)
  for id in world.game.players.ids:
    world.playerAnnals.add memory.readPlayerAnnals(id, careers[int(id)])
  for id in world.game.managers.ids:
    world.managerNotes.add memory.readNotes(histories[managerHistories].item(managerHistories,
                                                                             int(id)))

func readGuests(memory: OriginalMemory; world: World): seq[Guest] =
  ## The players who are made up for a team now, in the order of their numbers.
  for team in world.filledTeams:
    for id in world.game.clubs[team].squadPlayers:
      if int(id) >= world.game.players.len:
        result.add Guest(id: id, player: memory.readPlayer(id))
  result = result.sortedByIt(int(it.id))

func readFormerGuests(memory: OriginalMemory; count: int): seq[Guest] =
  ## Those behind the `count` real players whose places nobody else has got yet.
  result = @[]
  for number in count ..< mostPlayers:
    let id = PlayerId(number)
    if not memory.isUsed(id) and memory.nameAddresses(id).family != 0:
      result.add Guest(id: id, player: memory.readPlayer(id))

proc readWorld*(memory: OriginalMemory; histories: Histories): World =
  ## The game as it is now. A match that goes on is no part of it.
  result = World(game: memory.readGame, random: memory.readRandom, calendar: memory.readCalendar,
                 reports: memory.readReports(histories), deals: memory.readDeals,
                 transfers: memory.readTransfers, hostGrounds: memory.listHostGrounds,
                 lastSave: memory.readLastSave, filledTeams: memory.listClubsWithMadeUp,
                 lateEntrants: int(memory.read(lateEntrantsAt, uint8)))
  for competition in result.game.competitions.items.mitems:
    if competition.host == some(nobody): competition.host = none(ClubId)
  result.guests = memory.readGuests(result)
  result.formerGuests = memory.readFormerGuests(result.game.players.len)
  for id, competition in result.game.competitions:
    result.campaigns.add memory.readCampaign(id, competition)
  memory.readPast(histories, result)
  for country in memory.readRanking(result.game):
    result.europeanRanking.add RankedCountry(country: country.country, places: country.places)
  result.trophies = memory.readTrophies(result.game)
  result.desks = memory.readDesks(result.game)
  memory.readNamesAlone(result)
  result.plan.waitsForPlayer = memory.read(waitsForPlayerAt, uint8) != 0
