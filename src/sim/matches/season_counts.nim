## What a player did in a match goes into his records of the season, and has consequences: bonuses
## that his club pays, and matches that he has to miss.

import std/options
import ../teams
import ../players/[bans, morale]
import contests

type Performance* = object
  ## Somebody's part in a match.
  player*: PlayerId
  side*: MatchSide
  shirt*: int

const
  winBonusShare = 0.2 ## of the wage of a week
  goalBonusShare = 0.1
  missedForRed = 2 ## matches, outside of domestic ones

template playerOf*(contest: Contest; performance: Performance): untyped =
  contest.game.players[performance.player]

template appearanceOf*(contest: Contest; performance: Performance): untyped =
  contest.team(performance.side).appearances[performance.shirt]

func findPerformance*(contest: Contest; side: MatchSide; shirt: int): Option[Performance] =
  ## The part that whoever wore a shirt had in the match, if he played long enough for a rating.
  let appearance {.cursor.} = contest.team(side).appearances[shirt]
  if appearance.wearer.isSome and appearance.rating > 0:
    return some(Performance(player: appearance.wearer.get, side: side, shirt: shirt))
  none(Performance)

func isBest*(contest: Contest; performance: Performance): bool =
  ## Is he the man of the match?
  contest.match.bestTeam == contest.team(performance.side).club and
    contest.match.bestShirt == performance.shirt

func isFriendly*(contest: Contest): bool =
  contest.match.competition.get in contest.game.friendlies

func changeMorale*(contest: var Contest; performance: Performance; change: int) =
  ## Let something raise or lower a player's morale.
  template player: untyped = contest.playerOf(performance)
  player.changeMorale(change, contest.ageOf(player), contest.game.motivationFor(player.club.get),
                      contest.random)

func countMatch(record: var PlayingRecord; appearance: Appearance; isBest: bool) =
  inc record.games
  record.goals += appearance.goals
  record.assists += appearance.assists
  record.ratingSum += appearance.rating
  if isBest: inc record.bestMan

func countCards(record: var PlayingRecord; appearance: Appearance) =
  record.yellowCards += appearance.yellowCards
  if appearance.redCard > 0: inc record.redCards

func countPoints(record: var PlayingRecord; appearance: Appearance) =
  ## Those for a red card alone are not counted.
  if appearance.yellowCards > 0: record.discipline += appearance.disciplinePoints

func missedForPoints(before, now, season: int; today: Date; random: var Random): int =
  ## How many matches a player misses for his disciplinary points: some for the 21st, the 31st and
  ## the 41st, but fewer the later in the season.
  func reaches(limit: int): bool = before < limit and now >= limit
  func isBefore(month: int; year = season + 1): bool =
    today < Date(year: year, month: month, day: 1)
  if reaches(21): (if isBefore(12, season): 3 elif isBefore(3): 2 elif isBefore(5): 1 else: 0)
  elif reaches(31): (if isBefore(4): 2 elif isBefore(5): 1 else: 0)
  elif reaches(41): 2 + random.below(3)
  else: 0

func ban(contest: var Contest; performance: Performance; kind: BanKind;
         forPoints, forRedCard: int) =
  if forPoints + forRedCard == 0: return
  template player: untyped = contest.playerOf(performance)
  player.ban(kind, forPoints, forRedCard, contest.game.today.get)
  let missed = player.bans[kind].matches
  contest.changeMorale(performance, if missed >= 12: -10 elif missed >= 6: -5 else: -3)

func banForCards(contest: var Contest; performance: Performance; kind: BanKind; yellowCards: int) =
  ## Outside of domestic matches every second yellow card counts, and a red one twice.
  let appearance = contest.appearanceOf(performance)
  let isSecond = appearance.yellowCards > 0 and yellowCards mod 2 == 0
  contest.ban(performance, kind, forPoints = ord(isSecond),
              forRedCard = (if appearance.redCard > 0: missedForRed else: 0))

func payBonuses(contest: var Contest; performance: Performance) =
  ## A contract that has run out pays none.
  template player: untyped = contest.playerOf(performance)
  if player.isContractOver: return
  template bonuses: untyped = contest.clubOf(performance.side).accounts[playerBonuses]
  let hasWon = contest.team(performance.side).goals > contest.team(performance.side.other).goals
  if hasWon and winBonus in player.bonuses: bonuses += player.wage * winBonusShare
  if goalBonus in player.bonuses:
    bonuses += float(contest.appearanceOf(performance).goals) * player.wage * goalBonusShare

func countWithCards(record: var PlayingRecord; appearance: Appearance; isBest: bool) =
  record.countMatch(appearance, isBest)
  record.countCards(appearance)

func countDomestic(contest: var Contest; performance: Performance) =
  template player: untyped = contest.playerOf(performance)
  let appearance = contest.appearanceOf(performance)
  let isBest = contest.isBest(performance)
  let before = player.domesticSeason
  player.season.countWithCards(appearance, isBest)
  player.season.countPoints(appearance)
  player.domesticSeason.countWithCards(appearance, isBest)
  player.domesticSeason.countPoints(appearance)
  let forPoints = missedForPoints(before.discipline, player.domesticSeason.discipline,
                                  contest.game.season, contest.game.today.get, contest.random)
  let forRedCard = if appearance.redCard > 0: appearance.redCard + before.redCards else: 0
  contest.ban(performance, domesticBan, forPoints, forRedCard)

func countEuropean(contest: var Contest; performance: Performance) =
  template player: untyped = contest.playerOf(performance)
  let appearance = contest.appearanceOf(performance)
  let isBest = contest.isBest(performance)
  player.season.countWithCards(appearance, isBest)
  player.europeanSeason.countWithCards(appearance, isBest)
  contest.banForCards(performance, europeanBan, player.europeanSeason.yellowCards)

func countInternational(contest: var Contest; performance: Performance) =
  ## Friendly matches count too, but not the cards in them.
  template player: untyped = contest.playerOf(performance)
  let appearance = contest.appearanceOf(performance)
  inc player.caps
  player.goals += appearance.goals
  player.nationalSeason.countMatch(appearance, contest.isBest(performance))
  if contest.isFriendly: return
  player.nationalSeason.countCards(appearance)
  contest.banForCards(performance, internationalBan, player.nationalSeason.yellowCards)

func count*(contest: var Contest; performance: Performance) =
  ## Put what a player did into his records. Friendly matches of clubs do not count, nor do those
  ## of players under 21.
  case contest.game.competitions[contest.match.competition.get].kind
  of league, domesticCup:
    if contest.isFriendly: return
    contest.payBonuses(performance)
    contest.countDomestic(performance)
  of european:
    if contest.isFriendly: return
    contest.payBonuses(performance)
    contest.countEuropean(performance)
  of international:
    if not contest.clubOf(performance.side).isUnder21: contest.countInternational(performance)
