## A week of the players whose clubs are in leagues that nobody plays: their matches are made up.

import std/[math, options]
import games, habits, injuring, likings, morale, profiles, random, settling, squads, teams

type
  UnseenWeek* = object
    ## The week of one club.
    game*: Game
    club*: ClubId
    habits*: seq[Habits] ## of its squad, in the same order
    cameTooLate*: seq[bool] ## the same: who may not play in the English Premier League any more
    others*: Others
    random*: Random
    exchanges*: seq[Exchange] ## of players who will never be as good again
    hasPlayed: seq[bool]
    keepers, outfielders: int ## how many have played
  Afternoon = object
    ## What somebody did in his match.
    points: int ## how well he played, in hundredths of a rating
    rating: int
    goals, assists: int
    isBest, isBooked, isSentOff: bool

const
  greatRating = 8
  (leastRating, mostRating) = (4, 10)
  mostScored = 4 ## one more than the most goals and assists in a match
  cardChance = 500

func isAbsent(week: UnseenWeek; place: int): bool =
  let player = week.game.clubs[week.club].squad[place].get
  week.game.isLentOut(week.club, week.game.players[player]) or week.hasPlayed[place] or
    week.cameTooLate[place]

func isNeeded(week: var UnseenWeek; player: Player): bool =
  ## Is there a place in the team? Now and then there are substitutes.
  let isKeeper = player.positions[goalkeeper] > 0
  if isKeeper and week.keepers == 0: true
  else: week.outfielders < week.random.below(3) + 10 and not isKeeper

func isChosen(week: var UnseenWeek; player: Player): bool =
  ## Is he well, and too good to be left out?
  if player.daysInjured != 0: return false
  let level = player.physicalCondition * player.usualLevel div 100
  let clubLevel = week.game.clubs[week.club].standing(30, 170)
  let allowance = week.random.upTo(player.settled div 4 + 25) # none for the least settled
  level > clubLevel - allowance or week.random.isOneIn(4)

func countHits(random: var Random; attempts, against: int): int =
  ## How often something works that does so once in so many times.
  result = 0
  for attempt in 0 .. attempts:
    if random.upTo(against) == 0: inc result

func score(afternoon: var Afternoon; player: Player; spirit: int; random: var Random) =
  ## Goals, and passes to those who scored.
  let quality = afternoon.rating + 20
  let attack = 5 * player.positions[attacker] + player.attributes[shooting] - 10
  let service = 5 * max([player.positions[midfielder], player.positions[support],
                         player.positions[attacker]]) + player.attributes[creativity] - 10
  let goals = random.countHits(spirit div 2, 76 - floorDiv(quality * attack, 8))
  let assists = random.countHits(spirit div 5, 76 - quality * service div 8)
  afternoon.goals = min(goals, random.below(mostScored))
  afternoon.assists = min(assists, random.below(mostScored))

func play(week: var UnseenWeek; player: Player): Afternoon =
  ## How the match goes for somebody.
  template random: untyped = week.random
  template attributes: untyped = player.attributes
  var feat = player.physicalCondition * player.ability div 100
  let nerve = 3 * random.below(20)
  let spirit = (attributes[bigOccasion] * (nerve + 20) + (80 - nerve) * player.morale) div 100
  if random.below(20) > max(min((spirit - 10) div 3 + attributes[consistency], 20), 1):
    feat -= random.below(100)
  feat = min(max(feat + (spirit - 10) * random.below(5), 1), player.potential)
  let standard = week.game.clubs[week.game.clubs[week.club].nation.get].leagueStandard
  # In a weak league it is easy to shine.
  let base = int((200 - float(standard) * 2.5) * float(feat) * 0.005 + float(5 * (20 - standard)))
  result.points = (base + random.swing(100)) * 90 div 50 + 520
  result.rating = clamp(result.points div 100, leastRating, mostRating)
  if player.positions[goalkeeper] == 0: result.score(player, spirit, random)
  result.isBest = result.rating >= greatRating and
    random.upTo(2 * (mostRating - result.rating)) == 0
  result.isBooked = random.below(cardChance) < 5 * attributes[dirtiness]
  result.isSentOff = random.below(cardChance) < attributes[dirtiness]

func add(record: var PlayingRecord; afternoon: Afternoon) =
  record = record + PlayingRecord(games: 1, goals: afternoon.goals, assists: afternoon.assists,
                                  ratingSum: afternoon.rating, bestMan: ord(afternoon.isBest),
                                  yellowCards: ord(afternoon.isBooked),
                                  redCards: ord(afternoon.isSentOff))

func changeMood(week: var UnseenWeek; player: var Player; points: int) =
  ## A match far from the usual changes his morale.
  let surprise = points - week.game.usualRating
  if abs(surprise) < 100: return
  let change = (week.game.clubs[week.club].standing div 2 + surprise) * 3 div 100
  player.changeMorale(change, player.age(week.game.today.get),
                      week.game.motivationFor(player.club.get), week.random)

func riskInjury(week: var UnseenWeek; id: PlayerId; player: var Player) =
  if not week.random.isOneIn(105 - player.attributes[injuryProneness] * 90 div 20): return
  let accident = Accident(area: Area(week.random.below(2)), isInMatch: true)
  let exchange = week.game.injure(id, player, accident, week.others, week.random)
  if exchange.isSome: week.exchanges.add exchange.get

func takePart(week: var UnseenWeek; place: int; id: PlayerId) =
  ## Let somebody play, with all that follows from it.
  var player = week.game.players[id]
  let afternoon = week.play(player)
  player.season.add afternoon
  player.domesticSeason.add afternoon
  week.habits[place].noteRating(player, forClub, afternoon.rating)
  player.clubTune.attune(week.game.clubs[week.club].whim, week.game.liking(id, week.club),
                         afternoon.rating, week.random)
  week.changeMood(player, afternoon.points)
  player.settle
  player.condition = 100 * player.attributes[stamina] + 7000 + week.random.swing(500)
  week.riskInjury(id, player)
  week.game.players[id] = player
  week.hasPlayed[place] = true
  if player.positions[goalkeeper] > 0: inc week.keepers else: inc week.outfielders

func stayAway(week: var UnseenWeek; place: int; id: PlayerId) =
  ## Whoever is not in the team gets a middling form.
  template player: untyped = week.game.players[id]
  let rating = week.random.below(3) + 7 - week.random.below(4)
  week.habits[place].noteRating(player, forClub, rating)
  if player.daysInjured == 0: player.loseTouch

func passWeek*(week: var UnseenWeek) =
  ## Let chance ask players of the squad one after the other. So some can be asked, and left out,
  ## more than once.
  let size = week.game.clubs[week.club].squadSize
  week.hasPlayed = newSeq[bool](size)
  for attempt in 0 .. 2 * size:
    let place = week.random.below(size)
    if week.isAbsent(place): continue
    let id = week.game.clubs[week.club].squad[place].get
    if week.isNeeded(week.game.players[id]) and week.isChosen(week.game.players[id]):
      week.takePart(place, id)
    else: week.stayAway(place, id)
