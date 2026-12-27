## All of a game, read out of the original's memory and files, to compare it with one of the port's.

import std/[algorithm, options]
import ../mode/competition_info
import ../sim/squads
import ../world/worlds
import computer, guest_memory, host_grounds, layout, live_awards, live_deals, live_desk, live_draws,
    live_fixtures, live_game, live_histories, live_random, live_records, live_tables,
    manager_careers, original_competition_archive, sentences
from live_jobs import JobAnswer, listPeople

const
  (pointMoneyAt, winnerMoneyAt) = (0x28'u32, 0x38'u32) ## in a competition
  pointsAt = 0x81'u32 ## in a club: what it won in Europe this year, and then in those before
  longestPhoto = 12 ## letters in the name of a file
  nobody = ClubId(0) ## The first club is no real one, and stands where nothing was written yet.
  waitsForPlayerAt = 0xA44961'u32.listed
  lateEntrantsAt = 0xA44972'u32.listed

func readCalendar(memory: GuestMemory): Calendar =
  for date in memory.listMatchDays:
    for fixture in memory.readFixtures(date): result.add fixture
  for month, days in result.days.mpairs:
    for day, page in days.mpairs:
      for division, use in page.uses.mpairs:
        use = memory.readLeagueUse(Date(month: month, day: day), CompetitionId(division))

func cut(photo: string): string = photo[0 ..< min(photo.len, longestPhoto)]
  ## The name alone: after a long one the original's record has no room for the end of the text.

proc readCampaign(computer: Computer; id: CompetitionId; competition: Competition): Campaign =
  let memory = computer.memory
  let archive = computer.newCompetitionArchive
  let start = id.placeOf.address
  result = Campaign(entrants: memory.readEntrants(id), draw: memory.readDraw(id),
                    entered: memory.countEntered(id), seeds: memory.readSeeds(id),
                    finals: archive.readFinals(id), photo: archive.photoOf(id).file.cut,
                    pointMoney: memory.read(start + pointMoneyAt, float64),
                    winnerMoney: memory.read(start + winnerMoneyAt, float64))
  result.waiting = result.draw.len
  for final in result.finals.mitems:
    if final.host == some(nobody): final.host = none(ClubId)
  for group in 0 ..< competition.groups: result.tables.add memory.readTable(id, group)

func readClubAnnals(memory: GuestMemory; id: ClubId; past: seq[SeasonBook]): ClubAnnals =
  result = ClubAnnals(season: memory.readSeason(id).toPage, best: memory.readBest(id).toPage)
  for book in past: result.past.add book.toPage
  result.leaveToClub
  for division, place in result.expectedPlaces.mpairs:
    place = memory.readExpectedPlace(id, CompetitionId(division))
  for year, points in result.europeanPoints.mpairs:
    points = int(memory.read(id.placeOf.address + pointsAt + uint32(4 * year), int32))

func readPlayerAnnals(memory: GuestMemory; id: PlayerId; career: Career): PlayerAnnals =
  result = PlayerAnnals(habits: memory.readHabits(id), career: career)
  for competition, own in result.eligibilities.mpairs:
    own = memory.readEligibility(id, CompetitionId(competition))

func readDesks(memory: GuestMemory; game: Game): List[HumanId, Desk] =
  result.items.setLen(game.humans.len)
  for team in game.clubs.ids:
    for person in memory.listPeople(team, applied): result[person].applications.add team
    for person in memory.listPeople(team, refused): result[person].refusals.add team

func readTrophies(memory: GuestMemory; game: Game): Trophies =
  result.months = memory.readMonthlyAwards(game)
  for countries in result.months.mitems:
    for divisions in countries.mitems:
      for award in divisions.mitems:
        if award.isSome and award.get.club == nobody: award = none(MonthlyAward)
  for awards in memory.readAnnualAwards(game):
    if awards.season.isSome: result.seasons.add awards

func listHostGrounds(memory: GuestMemory): seq[ClubId] =
  for ground in memory.readHostGrounds:
    if ground != nobody: result.add ground

proc readPast(computer: Computer; world: World) =
  let memory = computer.memory
  let pastSeasons = computer.readPastSeasons(count = max(0, world.game.seasonsBegun - 1))
  for id in world.game.clubs.ids:
    world.clubAnnals.add memory.readClubAnnals(id, pastSeasons[int(id)])
  let careers = computer.readCareers
  for id in world.game.players.ids:
    world.playerAnnals.add memory.readPlayerAnnals(id, careers[int(id)])
  for id in world.game.managers.ids: world.managerNotes.add computer.readCareer(id)

func readGuests(memory: GuestMemory; world: World): seq[Guest] =
  ## The players who are made up for a team now, in the order of their numbers.
  for team in world.filledTeams:
    for id in world.game.clubs[team].squadPlayers:
      if int(id) >= world.game.players.len:
        result.add Guest(id: id, player: memory.readPlayer(id))
  result = result.sortedByIt(int(it.id))

proc readWorld*(computer: Computer): World =
  ## The game as it is now.
  let memory = computer.memory
  result = World(game: memory.readGame, random: memory.readRandom, calendar: memory.readCalendar,
                 reports: computer.readReports, deals: memory.readDeals,
                 transfers: memory.readTransfers, hostGrounds: memory.listHostGrounds,
                 lastSave: memory.readLastSave, filledTeams: memory.listClubsWithMadeUp,
                 lateEntrants: int(memory.read(lateEntrantsAt, uint8)))
  result.guests = memory.readGuests(result)
  for id, competition in result.game.competitions:
    result.campaigns.add computer.readCampaign(id, competition)
  computer.readPast(result)
  result.trophies = memory.readTrophies(result.game)
  result.desks = memory.readDesks(result.game)
  memory.readNamesAlone(result)
  result.plan.waitsForPlayer = memory.read(waitsForPlayerAt, uint8) != 0
