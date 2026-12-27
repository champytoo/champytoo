## What a match does to a player who took part: his morale, his reputation, his form, and how used
## he is to his team.

import std/options
import contests, habits, likings, season_counts, squads, team_spirit, teams

type
  Entry* = enum
    ## Whether a player has taken part in a competition this season, and for whom.
    notEntered, entered, enteredForOther, enteredForThird, cameTooLate
  Background* = object
    ## What the match changes of a player besides what is in his record as a `Player`.
    habits*: Habits
    entry*: Entry ## for the competition of the match

const
  leadMorale = 3
  mostImportance = 20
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
  let club = contest.clubOf(performance.side)
  let less = if club.isUnder21: contest.random.below(2) else: 0
  habits.noteRating(contest.playerOf(performance), if club.isNational: forCountry else: forClub,
                    contest.appearanceOf(performance).rating - less)

func attune(contest: var Contest; performance: Performance) =
  ## A player gets used to a team, faster the better he plays: his tune goes down to its whim, and
  ## stays there. Below 0 it starts again from the top.
  template player: untyped = contest.playerOf(performance)
  const patience = 35
  let id = contest.team(performance.side).club.get
  let whim = contest.game.clubs[id].whim
  let isNational = contest.game.isNational(id)
  let before = if isNational: player.nationalTune else: player.clubTune
  let liking = contest.game.liking(performance.player, id)
  let step = contest.random.below(11 - contest.appearanceOf(performance).rating) + 2
  var tune = before - (liking + patience) div step
  if whim in tune + 1 .. before: tune = whim
  if tune < 0: tune += 256
  if isNational: player.nationalTune = tune else: player.clubTune = tune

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
  let club = contest.clubOf(performance.side)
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

func expectedFor(wage, priceLevel: float; age: int): int =
  ## The reputation that a wage promises.
  int(wage / priceLevel * float(72 - 2 * clamp(age, 30, 35)) * wageShare + wageBase)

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
  player.reputation = min(max(reputation, expectedFor(player.wage, contest.game.priceLevel, age)),
                          highestReputation)

func react*(contest: var Contest; performance: Performance; background: var Background) =
  ## Let the match change a player who took part.
  template player: untyped = contest.playerOf(performance)
  let id = contest.team(performance.side).club.get
  contest.noteForm(performance, background.habits)
  contest.attune(performance)
  let judgement = contest.judgeMatch(performance)
  let doubt = if player.positions[goalkeeper] > 0: contest.random.below(3) else: 0
  contest.changeMorale(performance, clamp(judgement - doubt, -mostMoraleChange, mostMoraleChange))
  contest.changeReputation(performance, judgement)
  if not contest.game.isNational(id) and not contest.game.isBorrowed(id, player):
    player.settled = min(100, player.settled + 5)
  player.fitness = min(100, player.fitness + 2 + contest.random.below(2))
  if background.entry == notEntered: background.entry = entered

func rejoice*(contest: var Contest; performance: Performance) =
  ## Whoever wins likes it. With a draw nothing changes.
  let lead = contest.match.findLead(performance.side)
  if lead != 0:
    contest.changeMorale(performance, if lead > 0: leadMorale else: -leadMorale)
