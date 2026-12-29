## What a match leaves with everybody: those who played, those who did not, and their clubs.

import std/[algorithm, options]
import ../teams
import ../clubs/[club_records, neighbors]
import ../competitions/[competition_ranks, tables]
import ../players/[bans, habits, morale]
import ../teams/squads
import contests, permits, season_counts, team_spirit

# --- Reactions ---
# What a match does to a player who took part: his morale, his reputation, his form, and how used
# he is to his team.

type
  Background* = object
    ## What the match changes of a player besides what is in his record as a `Player`.
    habits*: Habits
    eligibility*: Eligibility ## for the competition of the match

const
  leadMorale = 3
  (leastResult, evenResult, mostResult) = (1, 500, 1000)
    ## how good the result is, in the hundredths of ratings
  goalWorth = 200
  greatRating = 800
  mostMoraleChange = 5
  highestReputation = 200
  headroom = 40 ## how far his reputation can be from what he is able to do and mostly shows
  # The reputation that players can reach by matches of each kind.
  (under21Level, friendlyLevel, internationalLevel) = (110, 50, 200)
  countryLevels: array[Country, int] = [110, 50, 110, 95, 110, 110, 80, 75, 90]
  otherCountryLevel = 60
  # What a wage says about a player: old players earn the same with less reputation.
  (wageBase, wageShare) = (58.0, 0.0002)

func countryLevel(game: Game; nation: Option[ClubId]): int =
  ## The reputation that a player can win in the clubs of a country.
  for country, level in countryLevels:
    let nations = game.leagues[country].nations
    if nations.len > 0 and nation == some(nations[0]): return level
  otherCountryLevel

func noteForm(contest: var Contest; performance: Performance; habits: var Habits) =
  ## The form for players under 21 is a little lower than their ratings say.
  template club: untyped = contest.clubOf(performance.side)
  let less = if club.isUnder21: contest.random.below(2) else: 0
  habits.noteRating(contest.playerOf(performance), if club.isNational: forCountry else: forClub,
                    contest.appearanceOf(performance).rating - less)

func adapt(contest: var Contest; performance: Performance) =
  ## A player gets used to a team.
  template player: untyped = contest.playerOf(performance)
  let id = contest.team(performance.side).club.get
  let personality = contest.game.clubs[id].personality
  let liking = contest.game.liking(performance.player, id,
                                   strangersAtHome in contest.mistakes)
  let rating = contest.appearanceOf(performance).rating
  if contest.game.isNational(id):
    player.nationalAdaptation.adapt(personality, liking, rating, contest.random)
  else: player.clubAdaptation.adapt(personality, liking, rating, contest.random)

func judgeMatch(contest: Contest; performance: Performance): int =
  ## How much better the match went for a player than usual, from about -8 to 8. In important
  ## matches his rating and the result count, in others not much does.
  let team {.cursor.} = contest.team(performance.side)
  let lead = contest.match.findLead(performance.side)
  let resultPoints = clamp(evenResult + goalWorth * lead, leastResult, mostResult)
  let points = (resultPoints + 100 * contest.appearanceOf(performance).rating) div 2
  let usual = contest.game.usualRating
  let value = (points * team.importance + usual * (mostImportance - team.importance)) div
              mostImportance
  (7 * (value - usual) + (if value > usual: 293 else: -293)) div 300

func findStage(contest: Contest; performance: Performance): int =
  ## The reputation up to which a match like this can raise a player's.
  let competition = contest.match.competition.get
  template club: untyped = contest.clubOf(performance.side)
  var level = contest.game.countryLevel(club.nation)
  if competition == contest.game.famous[under21Matches]: level = under21Level
  elif contest.isFriendly:
    level = if club.isNational: max(contest.clubOf(homeSide).standing,
                                    contest.clubOf(awaySide).standing)
            else: friendlyLevel
  elif club.isNational: level = internationalLevel
  else: level = max(level, 10 * contest.game.competitions[competition].standard)
  let points = 100 * contest.appearanceOf(performance).rating
  if points >= greatRating: min(highestReputation, level + points div 10 - 70) else: level

func ageing(contest: var Contest; age: int): int =
  ## The old lose a little reputation now and then, and the young win some.
  if age > contest.random.below(10) + 30: -contest.random.below(2)
  elif age < 24 - contest.random.below(8): contest.random.below(2)
  else: 0

func expectedFor(wage: float; age: int): int =
  ## The reputation that a wage promises.
  int(wage * float(72 - 2 * clamp(age, 30, 35)) * wageShare + wageBase)

func changeReputation(contest: var Contest; performance: Performance; judgement: int) =
  template player: untyped = contest.playerOf(performance)
  let age = contest.ageOf(player)
  let stage = contest.findStage(performance)
  var change = judgement
  if change > 0:
    if contest.game.competitions[contest.match.competition.get].kind > domesticCup: change *= 3
    change = min(change, max(0, stage - player.reputation))
  change += contest.ageing(age)
  let highest = min(player.ability + headroom, highestReputation)
  let lowest = max(1, player.usualLevel - headroom)
  let reputation = min(max(player.reputation + change, lowest), highest)
  player.reputation = min(max(reputation, expectedFor(player.wage, age)),
                          highestReputation)

func react*(contest: var Contest; performance: Performance; background: var Background) =
  ## Let the match change a player who took part.
  template player: untyped = contest.playerOf(performance)
  let id = contest.team(performance.side).club.get
  contest.noteForm(performance, background.habits)
  contest.adapt(performance)
  let judgement = contest.judgeMatch(performance)
  let doubt = if player.positions[goalkeeper] > 0: contest.random.below(3) else: 0
  contest.changeMorale(performance, clamp(judgement - doubt, -mostMoraleChange, mostMoraleChange))
  contest.changeReputation(performance, judgement)
  if not contest.game.isNational(id) and not contest.game.isBorrowed(id, player):
    player.settle
  player.fitness = min(100, player.fitness + 2 + contest.random.below(2))
  if background.eligibility == isFree: background.eligibility = hasPlayed

func rejoice(contest: var Contest; performance: Performance) =
  ## Whoever wins likes it. With a draw nothing changes.
  let lead = contest.match.findLead(performance.side)
  if lead != 0:
    contest.changeMorale(performance, if lead > 0: leadMorale else: -leadMorale)

# --- Left out ---
# What a match means for those who have not played: some of them forget how it was to be a part of
# the team, others have one match less to miss.

const usualRating = 7 ## that of a substitute who stays on the bench

func shirtOf(contest: Contest; side: MatchSide; player: PlayerId): Option[int] =
  for shirt, worn in contest.clubOf(side).shirts:
    if worn.wearer == some(player): return some(int(shirt))
  none(int)

proc isFree(contest: var Contest; side: MatchSide; id: PlayerId): bool =
  ## Could the club have let him play?
  let competition {.cursor.} = contest.game.competitions[contest.match.competition.get]
  template player: untyped = contest.game.players[id]
  player.daysInjured == 0 and
    (contest.isFriendly or
     player.bans[competition.banKind].state(contest.game.today.get) != bannedNow) and
    not contest.game.isBorrowed(contest.team(side).club.get, player) and
    not contest.stage.isWithCountry(contest, id) and
    contest.stage.findCupBar(contest, side, id).isNone

func loseTouch(contest: var Contest; id: PlayerId; habits: var Habits; isOnBench: bool) =
  ## Somebody who has not played for his club gets a middling form, and settles less.
  template player: untyped = contest.game.players[id]
  let rating = if isOnBench: usualRating
               else: usualRating + contest.random.below(3) - contest.random.below(4)
  habits.noteRating(player, forClub, rating)
  player.loseTouch

proc sitOut*(contest: var Contest; side: MatchSide; id: PlayerId; habits: var Habits) =
  ## Let the match pass for somebody of a team, whether he played or not.
  let shirt = contest.shirtOf(side, id)
  let hasPlayed = shirt.isSome and contest.team(side).appearances[shirt.get].rating > 0
  if not hasPlayed and not contest.game.isNational(contest.team(side).club.get) and
      contest.isFree(side, id):
    contest.loseTouch(id, habits, isOnBench = shirt.isSome and shirt.get > lineupSize)
  if shirt.isSome and shirt.get <= contest.lastShirt or contest.isFriendly: return
  let kind = contest.game.competitions[contest.match.competition.get].banKind
  template ban: untyped = contest.game.players[id].bans[kind]
  if ban.state(contest.game.today.get) == bannedNow: ban.serve

# --- After match ---
# What a match leaves with the players who took part and with their clubs.

type
  Backgrounds* = array[MatchSide, array[1 .. shirtCount, Background]]
  RecordBooks* = array[MatchSide, ClubRecords]

func findBest(contest: Contest): Option[Performance] =
  ## The man of the match.
  if contest.match.bestTeam.isNone or contest.match.bestShirt == 0: return
  let side = contest.match.findSide(contest.match.bestTeam.get)
  let shirt = contest.match.bestShirt
  if side.isSome:
    let wearer = contest.clubOf(side.get).shirts[shirt].wearer
    if wearer.isSome: return some(Performance(player: wearer.get, side: side.get, shirt: shirt))
  none(Performance)

func settle*(contest: var Contest; backgrounds: var Backgrounds; books: var RecordBooks) =
  ## Let the match count.
  let isCounted = not contest.isFriendly
  for side in MatchSide:
    for shirt in 1 .. contest.lastShirt:
      let performance = contest.findPerformance(side, shirt)
      if performance.isNone: continue
      contest.rejoice(performance.get)
      contest.count(performance.get)
      contest.react(performance.get, backgrounds[side][shirt])
      if isCounted: books[side].notePerformance(contest, performance.get)
    if isCounted: books[side].noteAverages(contest, side)
  let best = contest.findBest
  if isCounted and best.isSome: books[best.get.side].noteBest(contest, best.get)

# --- Importance ---
# How important a match is for a team, from 1 to 20.

const
  # The later the round of a great cup, the more its importance counts, in percent.
  roundShares = [(64, 75), (32, 80), (16, 85), (8, 90), (4, 95)]
  near = 50 ## a neighbour is less far away
  mostRespect = 50 ## what a much better opponent adds, in tenths

func expectPoints(table: LeagueTable; line: Standing): int =
  ## What a team will have in the end if it goes on like this.
  if line.played == 0: 0 else: table.matches * line.points div line.played

func findGoals(table: LeagueTable; fate: Fate): seq[int] =
  ## The places, counted from 0, that a team still wants to reach or to stay above.
  let count = table.lines.len
  result = @[]
  if fate != champion: result.add 0
  if table.goUp > 0 and fate notin {champion, goesUp}: result.add table.goUp - 1
  if table.playToGoUp > 0 and fate notin {champion, goesUp, inPlayoffs}:
    result.add table.goUp + table.playToGoUp - 1
  if table.playToStay > 0 and fate notin {inPlayoffs, goesDown}:
    result.add count - table.goDown - table.playToStay - 1
  if table.goDown > 0 and fate != goesDown: result.add count - table.goDown - 1

func findTension(table: LeagueTable; line: Standing): int =
  ## How much a team needs its points, in percent: all that it can still win for a place that it
  ## only just reaches. Early in the season it matters less.
  var expected: seq[int]
  for other in table.lines: expected.add table.expectPoints(other)
  expected.sort(Descending)
  let most = line.points + table.pointsPerWin * (table.matches - line.played)
  for goal in table.findGoals(line.fate):
    if expected[goal] in line.points + 1 .. most:
      result = max(result, 100 * (expected[goal] - line.points) div (most - line.points))
  let lateSeason = 3 * table.matches div 4
  result = result * min(line.played, lateSeason) div lateSeason

func findRoundShare(game: Game; id: CompetitionId): int =
  ## What a match of a cup counts, by how many teams are left. In final tournaments all count fully.
  if game.isMajor(id) and id notin [game.famous[worldCup], game.famous[europeanChampionship]]:
    for (teams, share) in roundShares:
      if game.competitions[id].teamsLeft >= teams: return share
  100

func isNeighbour(game: Game; one, other: ClubId): bool =
  ## Are both teams from the same town?
  game.countryOf(one) == game.countryOf(other) and game.clubs[one].town == game.clubs[other].town

func findImportance*(contest: Contest; side: MatchSide; table: Option[LeagueTable]): int =
  ## The importance of the match for a team, which has a line in the table if there is one.
  template game: untyped = contest.game
  let id = contest.match.competition.get
  let (own, other) = (contest.team(side).club.get, contest.team(side.other).club.get)
  result = 10 * game.competitions[id].importance
  if table.isSome: result += table.get.findTension(table.get.findLine(own).get)
  else: result = result * game.findRoundShare(id) div 100
  let distance = game.clubs[own].findDistance(game.clubs[other])
  if game.isNeighbour(own, other): result *= 2
  elif distance.isSome and distance.get < near: result = result * (20 - distance.get div 5) div 10
  let respect = game.clubs[other].standing - game.clubs[own].standing
  result = clamp((result + clamp(respect, 0, mostRespect)) div 10, 1, 20)
