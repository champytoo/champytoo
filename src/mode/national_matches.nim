## Matches of countries, where the young teams of both meet on the day before, and the friendly ones
## of a season.

import std/options
import ../sim/[games, national_friendlies, season_days, teams]
import ../ui/[display, friendly_news]
import arranging, competition_office, cups, fixture_office, free_days

const
  aroundInternationals* = -4 .. 1 ## days without league matches
  aroundFriendlies = -2 .. 1

type Wave = enum
  ## In which order countries look for opponents.
  importantFirst, thenAllGood

proc arrangeUnder21(office: CompetitionOffice; teams: array[MatchSide, Option[ClubId]];
                    date: Date) =
  ## Let the young players of two countries meet.
  if teams[homeSide].isNone or teams[awaySide].isNone: return
  let young = [teams[homeSide].get, teams[awaySide].get]
  office.fixtures.refresh(young)
  office.fixtures.book(Proposal(teams: young,
                                competition: office.fixtures.game.findFriendlyCompetition(young)),
                       date)

proc arrangeWithUnder21*(office: CompetitionOffice; display: Display; game: Game;
                         proposal: Proposal; date: Date) =
  ## Arrange a match of two countries, and one of their young teams. The names have to be known in
  ## the game.
  office.fixtures.arrange(display, Arrangement(start: date, proposal: proposal))
  office.arrangeUnder21([homeSide: game.findUnder21(proposal.teams[homeSide]),
                         awaySide: game.findUnder21(proposal.teams[awaySide])],
                        date.dayBefore)

proc planFriendlies(office: CompetitionOffice): CompetitionId =
  ## Set the days, and keep leagues from playing on them.
  result = office.game.famous[internationalFriendlies]
  office.startSeason(result, @[])
  office.planRounds(result, friendlyRounds)
  for round in 0 .. friendlyRounds.high:
    if round.isWithoutFriendlies(office.game.season):
      office.game.competitions[result].rounds[round].date = none(Date)
  office.storeCompetition(result)
  office.keepLeaguesFree(result, 0 .. friendlyRounds.high, aroundFriendlies, isPause = true)

proc findOpponents(office: CompetitionOffice; game: Game; cup: CompetitionId; team: ClubId) =
  ## Look for an opponent on each day that a country is free.
  let fixtures = office.fixtures
  var search = FriendlySearch(team: team)
  for round in game.competitions[cup].rounds:
    if round.date.isNone or not game.canPlayFriendly(team, round.date.get, fixtures.fixturesOn,
                                                     fixtures.leagueDays): continue
    search.date = round.date.get
    var random = office.readRandom
    let offer = game.findOffer(search, fixtures.fixturesOn, fixtures.leagueDays, random,
                               mixesUpHosts = office.mixesUpHosts)
    office.storeRandom(random)
    if offer.isNone: continue
    let (opponent, isAtHome) = (offer.get.opponent, offer.get.isAtHome)
    let teams = if isAtHome: [team, opponent] else: [opponent, team]
    search.awayMatches += ord(not isAtHome)
    fixtures.book(Proposal(competition: cup, teams: teams), search.date)
    office.arrangeUnder21([game.findUnder21(teams[0]), game.findUnder21(teams[1])],
                          search.date.dayBefore)
    search.met.add opponent

proc tellFriendlies(office: CompetitionOffice; display: Display; game: Game; cup: CompetitionId;
                    team: ClubId) =
  ## Tell whom an important country plays.
  var opponents: seq[ClubId]
  for round in game.competitions[cup].rounds:
    if round.date.isNone: continue
    for fixture in office.fixtures.fixturesOn(round.date.get, some(team)):
      if fixture.competition in game.friendlies:
        opponents.add(if fixture.teams[homeSide] == team: fixture.teams[awaySide]
                      else: fixture.teams[homeSide])
  if opponents.len > 0 and (game.isPlayed(team) or game.leagues[england].isPlayed):
    display.tell(game.tellAboutFriendlies(team, opponents))

proc arrangeNationalFriendlies*(office: CompetitionOffice; display: Display) =
  ## On the first day of a season, find opponents for all countries, and tell who they are.
  if not office.game.today.get.isOn(seasonStart): return
  let cup = office.planFriendlies
  let game = office.readGame
  for wave in Wave:
    for team in game.clubs.ids:
      let isLooking = case wave
        of importantFirst: game.isImportant(team)
        of thenAllGood: game.isGoodEnough(team)
      if game.hasFriendlies(team) and isLooking: office.findOpponents(game, cup, team)
  for team in game.clubs.ids:
    if game.hasFriendlies(team) and game.isImportant(team):
      office.tellFriendlies(display, game, cup, team)
