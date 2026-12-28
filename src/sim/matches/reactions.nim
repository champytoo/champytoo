## What a match does to a player who took part: his morale, his reputation, his form, and how used
## he is to his team.

import std/options
import ../teams
import ../competitions/eligibility
import ../players/[habits, likings, settling]
import ../teams/squads
import contests, season_counts, team_spirit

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

func rejoice*(contest: var Contest; performance: Performance) =
  ## Whoever wins likes it. With a draw nothing changes.
  let lead = contest.match.findLead(performance.side)
  if lead != 0:
    contest.changeMorale(performance, if lead > 0: leadMorale else: -leadMorale)
