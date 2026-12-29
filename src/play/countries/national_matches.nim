## Matches of countries: friendlies, and the last places at a tournament.

import std/[options, sequtils]
import ../../sim/[calendar, games, random, teams]
import ../../sim/competitions/[cup_draws, friendlies]
import ../../sim/countries/tournaments
import ../../ui/[display, match_news]
import ../competitions/[cups, organizer, season_outcomes]
import ../matches/arranging
import between_countries

# --- National matches ---
# Matches of countries, where the young teams of both meet on the day before, and the friendly ones
# of a season.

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

# --- National playoffs ---
# Two matches between countries that were second in their groups, for the last places in the World
# Cup.

const
  swaps = 8
  places = 14 ## Who was expected to be among so many is no surprise.

proc prepare(organizer: Organizer; plan: PlayoffsPlan) =
  let (cup, finals) = (organizer.game.famous[plan.cup], organizer.game.famous[plan.finals])
  organizer.startSeason(cup, @[])
  organizer.game.competitions[cup].host = organizer.game.competitions[finals].host
  organizer.planRounds(cup, playoffRounds(organizer.game.season))

proc findSeconds(organizer: Organizer; plan: PlayoffsPlan): seq[Spot] =
  ## Where those are who have another chance.
  const second = 1
  let id = organizer.game.famous[plan.qualifiers]
  result = @[]
  for group in 0 ..< organizer.game.competitions[id].groups:
    result.add Spot(competition: id, group: group, line: second)

proc drawPlayoffs(organizer: Organizer; display: Display; plan: PlayoffsPlan) =
  ## Chance decides who meets whom.
  let cup = organizer.game.famous[plan.cup]
  var teams: seq[ClubId]
  for spot in organizer.findSeconds(plan):
    let line = organizer.lineOf(spot)
    if line.fate == inPlayoffs: teams.add line.club
  for team in teams: organizer.addEntrant(cup, team)
  for _ in 1 .. swaps:
    let first = organizer.random.below(teams.len)
    swap(teams[first], teams[organizer.random.below(teams.len)])
  organizer.enterDraw(cup, teams)
  let ties = organizer.contendersOf(cup).pairInOrder(organizer.random)
  organizer.keepTies(cup, ties)
  for tie in ties: organizer.arrangeTie(display, cup, 0, tie)

proc sendWinners(organizer: Organizer; display: Display; plan: PlayoffsPlan) =
  ## The winners come to the finals.
  let contenders = organizer.contendersOf(organizer.game.famous[plan.cup])
  let winners = contenders[0 ..< contenders.len div 2].mapIt(it.team)
  for spot in organizer.findSeconds(plan):
    let line = organizer.lineOf(spot)
    if some(line.club) in winners: organizer.comeThrough(display, spot, line.fate, places)

proc holdNationalPlayoffs*(organizer: Organizer; display: Display; plan: PlayoffsPlan) =
  ## What these playoffs do every day.
  if organizer.game.season.inFourYears != plan.season: return
  if organizer.game.today.get.isOn(seasonStart): organizer.prepare(plan)
  if organizer.findEnding(organizer.game.famous[plan.qualifiers]) == justEnded:
    organizer.drawPlayoffs(display, plan)
  elif organizer.findEnding(organizer.game.famous[plan.cup]) == justEnded:
    organizer.sendWinners(display, plan)
