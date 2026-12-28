## Matches of countries, where the young teams of both meet on the day before, and the friendly ones
## of a season.

import std/options
import ../../sim/[games, season_days, teams]
import ../../sim/countries/national_friendlies
import ../../ui/[display, friendly_news]
import ../competitions/[cups, organizer]
import ../matches/[arranging, match_planner]
import free_days

const
  aroundInternationals* = -4 .. 1 ## days without league matches
  aroundFriendlies = -2 .. 1

type Wave = enum
  ## In which order countries look for opponents.
  importantFirst, thenAllGood

proc arrangeUnder21(organizer: Organizer; teams: array[MatchSide, Option[ClubId]];
                    date: Date) =
  ## Let the young players of two countries meet.
  if teams[homeSide].isNone or teams[awaySide].isNone: return
  let young = [teams[homeSide].get, teams[awaySide].get]
  organizer.planner.book(Proposal(teams: young,
                                  competition: organizer.game.findFriendlyCompetition(young)),
                         date)

proc arrangeWithUnder21*(organizer: Organizer; display: Display;
                         proposal: Proposal; date: Date) =
  ## Arrange a match of two countries, and one of their young teams.
  organizer.planner.arrange(display, Arrangement(start: date, proposal: proposal))
  organizer.arrangeUnder21([homeSide: organizer.game.findUnder21(proposal.teams[homeSide]),
                            awaySide: organizer.game.findUnder21(proposal.teams[awaySide])],
                           date.dayBefore)

proc planFriendlies(organizer: Organizer): CompetitionId =
  ## Set the days, and keep leagues from playing on them.
  result = organizer.game.famous[internationalFriendlies]
  organizer.startSeason(result, @[])
  organizer.planRounds(result, friendlyRounds)
  for round in 0 .. friendlyRounds.high:
    if round.isWithoutFriendlies(organizer.game.season):
      organizer.game.competitions[result].rounds[round].date = none(Date)
  organizer.keepLeaguesFree(result, 0 .. friendlyRounds.high, aroundFriendlies, isPause = true)

proc findOpponents(organizer: Organizer; cup: CompetitionId; team: ClubId) =
  ## Look for an opponent on each day that a country is free.
  template game: untyped = organizer.game
  let fixtures = organizer.planner
  var search = FriendlySearch(team: team)
  for round in game.competitions[cup].rounds:
    if round.date.isNone or not game.canPlayFriendly(team, round.date.get, fixtures.fixturesOn,
                                                     fixtures.leagueDays): continue
    search.date = round.date.get
    let offer = game.findOffer(search, fixtures.fixturesOn, fixtures.leagueDays, organizer.random,
                               mixesUpHosts = mixedUpHosts in organizer.kept)
    if offer.isNone: continue
    let (opponent, isAtHome) = (offer.get.opponent, offer.get.isAtHome)
    let teams = if isAtHome: [team, opponent] else: [opponent, team]
    search.awayMatches += ord(not isAtHome)
    fixtures.book(Proposal(competition: cup, teams: teams), search.date)
    organizer.arrangeUnder21([game.findUnder21(teams[0]), game.findUnder21(teams[1])],
                             search.date.dayBefore)
    search.met.add opponent

proc tellFriendlies(organizer: Organizer; display: Display; cup: CompetitionId;
                    team: ClubId) =
  ## Tell whom an important country plays.
  template game: untyped = organizer.game
  var opponents: seq[ClubId]
  for round in game.competitions[cup].rounds:
    if round.date.isNone: continue
    for fixture in organizer.planner.fixturesOn(round.date.get, some(team)):
      if fixture.competition in game.friendlies:
        opponents.add(if fixture.teams[homeSide] == team: fixture.teams[awaySide]
                      else: fixture.teams[homeSide])
  if opponents.len > 0 and (game.isPlayed(team) or game.leagues[england].isPlayed):
    display.tell(game.tellAboutFriendlies(team, opponents))

proc arrangeNationalFriendlies*(organizer: Organizer; display: Display) =
  ## On the first day of a season, find opponents for all countries, and tell who they are.
  if not organizer.game.today.get.isOn(seasonStart): return
  let cup = organizer.planFriendlies
  template game: untyped = organizer.game
  for wave in Wave:
    for team in game.clubs.ids:
      let isLooking = case wave
        of importantFirst: game.isImportant(team)
        of thenAllGood: game.isGoodEnough(team)
      if game.hasFriendlies(team) and isLooking: organizer.findOpponents(cup, team)
  for team in game.clubs.ids:
    if game.hasFriendlies(team) and game.isImportant(team):
      organizer.tellFriendlies(display, cup, team)
