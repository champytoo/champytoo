## The match that is played now, and what it leaves in a world.

import std/options
import ../sim/[bugs, teams]
import ../sim/clubs/neighbors
import ../sim/matches/[after_match, contests, crowds, permits, season_counts]
import ../ui/names
import bookkeeping, guests, player_facts, worlds

# --- Match in progress ---
# The match that is played now. Its rules borrow the game for as long as they work on it. Everybody
# else sees it as they have left it, once it is taken back.

proc noteNames(world: World; contest: Contest) =
  ## Write down who wears each shirt, for reports that somebody reads when he is long gone. Guests
  ## who are gone already have had theirs written down.
  for side, team in contest.match.teams:
    for shirt, appearance in team.appearances:
      if appearance.wearer.isNone or int(appearance.wearer.get) >= contest.game.players.len:
        continue
      template player: untyped = contest.game.players[appearance.wearer.get]
      world.current.names[side][shirt] = ReportedName(
        firstName: player.firstName, secondName: player.secondName, player: appearance.wearer)

proc lend*(world: World; contest: var Contest) =
  ## Give the rules of a match the game, with the guests of both teams, until it is taken back.
  contest.game = world.lendGame
  contest.match = world.current.match
  contest.skills = world.current.skills
  contest.skilledPlaces = world.current.skilledPlaces
  contest.random = world.random

proc takeBack*(world: World; contest: var Contest) =
  ## Get the game back as the match has changed it, unless that was done already.
  if contest.game.players.len == 0: return
  world.noteNames(contest)
  world.current.match = contest.match
  world.current.skills = contest.skills
  world.current.skilledPlaces = contest.skilledPlaces
  world.random = contest.random
  world.takeBackGame(contest.game)

template withContest*(world: World; place: Stage; misses: set[OldMistake];
                      contest, action: untyped) =
  ## Let rules work on the match as a `contest`.
  block:
    var contest {.inject.} = Contest(stage: place, mistakes: misses)
    world.lend(contest)
    try: action
    finally: world.takeBack(contest)

# --- Match traces ---
# What a match leaves in a world: with the clubs and players, in the calendar and as a report. The
# match has the game itself, so only what is written down elsewhere is done here.

func weigh*(world: World; contest: var Contest) =
  ## Work out how important the match is for both sides.
  let competition = contest.match.competition.get
  let campaign {.cursor.} = world.campaigns[competition]
  for side in MatchSide:
    var table = none(LeagueTable)
    if contest.match.rules.isInGroups:
      let place = campaign.findPlace(contest.team(side).club.get)
      if place.isSome: table = some(campaign.tables[place.get.group])
    contest.team(side).importance = contest.findImportance(side, table)

func fillGround*(world: World; contest: var Contest; kept: set[Bug]) =
  ## Let the crowd come and pay. A club does not count who comes to friendly matches, as it builds
  ## seats by that.
  contest.fillGround
  contest.takeMoney
  contest.countMatch
  let home = contest.team(homeSide).club.get
  if contest.game.isAtHome(home, contest.match.venue) and
      (friendlyCrowds in kept or not contest.isFriendly):
    world.clubAnnals[home].season.records.crowds.noteCrowd(contest)

func fillUpForMatch*(world: World; team: ClubId) =
  ## Let guests come to a team of the current match, if too few of its players can play.
  let match = world.current.match
  world.fillUpTeam(team, proc (game: Game; player: PlayerId): bool =
    let competition = match.competition.get
    game.canStandIn(player, team, match, world.findCupBar(game, player, team, competition),
                    game.banIn(player, some(competition))))

func readBackgrounds(world: World; contest: Contest): Backgrounds =
  ## What is behind everybody who has played. Guests have no past.
  let competition = int(contest.match.competition.get)
  result = default(Backgrounds)
  for side in MatchSide:
    for shirt in 1 .. contest.lastShirt:
      let performance = contest.findPerformance(side, shirt)
      if performance.isNone or world.isGuest(performance.get.player): continue
      let annals {.cursor.} = world.playerAnnals[performance.get.player]
      result[side][shirt] = Background(habits: annals.habits,
                                       eligibility: annals.eligibilities[competition])

func storeBackgrounds(world: World; contest: Contest; backgrounds: Backgrounds) =
  let competition = int(contest.match.competition.get)
  for side in MatchSide:
    for shirt in 1 .. contest.lastShirt:
      let performance = contest.findPerformance(side, shirt)
      if performance.isNone or world.isGuest(performance.get.player): continue
      template annals: untyped = world.playerAnnals[performance.get.player]
      annals.habits = backgrounds[side][shirt].habits
      annals.eligibilities[competition] = backgrounds[side][shirt].eligibility

func nameHolders(world: World; game: Game; records: var ClubRecords) =
  ## Write down the names of those who have just set a record.
  template nameHolder(record: untyped) =
    if record.holder.isSome:
      let (first, second) = world.namesOf(game.players[record.holder.get])
      record.names = HolderNames(first: first, second: second)
      record.holder = none(PlayerId)
  for record in records.seasons.mitems: nameHolder(record)
  nameHolder(records.bestAverage)
  nameHolder(records.goalsInMatch)

func settle*(world: World; contest: var Contest) =
  ## Let the match count for those who took part.
  var backgrounds = world.readBackgrounds(contest)
  var books: RecordBooks
  template records(side: MatchSide): untyped =
    world.clubAnnals[contest.team(side).club.get].season.records
  for side, book in books.mpairs: book = records(side)
  contest.settle(backgrounds, books)
  world.storeBackgrounds(contest, backgrounds)
  for side, book in books.mpairs:
    world.nameHolders(contest.game, book)
    records(side) = book

func isMember(game: Game; team: ClubId; player: PlayerId): bool =
  ## Can somebody play for a team? For a country these are all of its people, and nobody belongs to
  ## a team of players under 21 alone.
  template member: untyped = game.players[player]
  if game.isNational(team): member.nation == some(team)
  elif member.isOnLoan: member.loanClub == some(team)
  else: member.club == some(team)

proc sitOut*(world: World; contest: var Contest) =
  ## Let the match pass for everybody else.
  var members: array[MatchSide, seq[PlayerId]] # one team after the other, as each needs some luck
  for id in world.playerAnnals.ids:
    for side, team in contest.match.teams:
      if contest.game.isMember(team.club.get, id): members[side].add id
  for side, ids in members:
    for id in ids: contest.sitOut(side, id, world.playerAnnals[id].habits)

func fileReport(world: World; match: CurrentMatch): int =
  ## Keep what is known of a match, and return the number of its report. What is only of use during
  ## the match is left out.
  var report = MatchReport(match: match.match, names: match.names)
  report.occasion = world.game.nameRound(match.match.competition.get, match.match.round, shortForm)
  report.match.minute = 0
  report.match.period = firstHalf
  report.match.injuryTime = 0
  for team in report.match.teams.mitems:
    for appearance in team.appearances.mitems: (appearance.ownLevel, appearance.level) = (0, 0)
  world.reports.add report
  world.reports.len

func noteResult*(world: World; fixture: Fixture; hasReport: bool) =
  ## Write into the calendar how the current match has ended.
  let match {.cursor.} = world.current.match
  var played = fixture
  played.isPlayed = true
  played.decision = match.decision
  for side, team in match.teams: played.goals[side] = team.goals
  if hasReport: played.report = some(world.fileReport(world.current))
  world.calendar.change(played)
