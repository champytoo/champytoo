## Whether players are there for a match, by the port's rules and the memory of the original.

import std/options
import original_saves/[fixture_reader, game_reader, league_table_reader, original_memory,
                       season_reader]
import sim/games
import sim/competitions/fixtures
import sim/matches/permits
import sim/players/bans
import sim/teams/availability
import partial_game

type Permits* = ref object
  memory: OriginalMemory
  partial: PartialGame

proc newPermits*(memory: OriginalMemory): Permits =
  Permits(memory: memory, partial: newPartialGame(memory))

template game(permits: Permits): Game = permits.partial.game

proc refresh(permits: Permits; player: PlayerId; competition: Option[CompetitionId]) =
  permits.partial.refreshFacts
  permits.partial.refresh(player)
  if competition.isSome: permits.partial.refresh(competition.get)

proc findBan*(permits: Permits; player: PlayerId; competition: Option[CompetitionId]): BanState =
  ## Is he banned from a competition, or at home if none is given?
  permits.refresh(player, competition)
  permits.game.banIn(player, competition)

proc findCupBar*(permits: Permits; player: PlayerId; team: ClubId;
                 competition: CompetitionId): Option[Notice] =
  ## Why a player of a team is not allowed in a competition.
  permits.refresh(player, some(competition))
  permits.partial.refresh(team)
  let club = permits.game.players[player].club
  permits.game.findCupBar(
    player, team, competition, permits.memory.readEligibility(player, competition),
    isOwnClubEntered = club.isSome and club.get in permits.memory.readEntrants(competition))

proc findUnder21(permits: Permits; country: ClubId): Option[ClubId] =
  ## A country's team of players under 21. Only such teams are asked for their names.
  let name = permits.memory.readClub(country).longName & " U21"
  for number in 0 ..< permits.memory.count(clubTable):
    var club: Club
    permits.memory.refresh(ClubId(number), club)
    if club.isUnder21 and permits.memory.readClub(ClubId(number)).longName == name:
      return some(ClubId(number))
  none(ClubId)

proc isAwayWithCountry*(permits: Permits; id: PlayerId): bool =
  ## Is he with his national team now?
  let memory = permits.memory
  permits.refresh(id, none(CompetitionId))
  let player = permits.game.players[id]
  let country = player.nation.get
  let under21 = if player.callUp == inUnder21Team: permits.findUnder21(country) else: none(ClubId)
  for team in [under21.get(country), player.club.get]: permits.partial.refresh(team)
  let division = permits.game.clubs[player.club.get].division
  if division.isSome: permits.partial.refresh(division.get)
  permits.game.isAwayWithCountry(id, under21,
    proc (date: Date; club: Option[ClubId]): seq[Fixture] = memory.readFixtures(date, club))
