## A week of the players whose clubs are in leagues that nobody plays: their matches are made up.

import std/[math, options]
import ../[games, random, teams]
import ../players/[habits, likings, morale, settling]
import ../start/profiles
import ../teams/squads
import injuring

type
  UnseenWeek* = object
    ## The week of one club.
    club*: ClubId
    habits*: seq[Habits] ## of its squad, in the same order
    cameTooLate*: seq[bool] ## the same: who may not play in the English Premier League any more
    others*: Others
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

func isAbsent(week: UnseenWeek; game: Game; place: int): bool =
  let player = game.clubs[week.club].squad[place].get
  game.isLentOut(week.club, game.players[player]) or week.hasPlayed[place] or
    week.cameTooLate[place]

func isNeeded(week: UnseenWeek; player: Player; random: var Random): bool =
  ## Is there a place in the team? Now and then there are substitutes.
  let isKeeper = player.positions[goalkeeper] > 0
  if isKeeper and week.keepers == 0: true
  else: week.outfielders < random.below(3) + 10 and not isKeeper

func isChosen(game: Game; club: ClubId; player: Player; random: var Random): bool =
  ## Is he well, and too good to be left out?
  if player.daysInjured != 0: return false
  let level = player.physicalCondition * player.usualLevel div 100
  let clubLevel = game.clubs[club].standing(30, 170)
  let allowance = random.upTo(player.settled div 4 + 25) # none for the least settled
  level > clubLevel - allowance or random.isOneIn(4)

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

func play(game: Game; club: ClubId; player: Player; random: var Random): Afternoon =
  ## How the match goes for somebody.
  template attributes: untyped = player.attributes
  var feat = player.physicalCondition * player.ability div 100
  let nerve = 3 * random.below(20)
  let spirit = (attributes[bigOccasion] * (nerve + 20) + (80 - nerve) * player.morale) div 100
  if random.below(20) > max(min((spirit - 10) div 3 + attributes[consistency], 20), 1):
    feat -= random.below(100)
  feat = min(max(feat + (spirit - 10) * random.below(5), 1), player.potential)
  let standard = game.clubs[game.clubs[club].nation.get].leagueStandard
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

func changeMood(player: var Player; game: Game; club: ClubId; points: int; random: var Random) =
  ## A match far from the usual changes his morale.
  let surprise = points - game.usualRating
  if abs(surprise) < 100: return
  let change = (game.clubs[club].standing div 2 + surprise) * 3 div 100
  player.changeMorale(change, player.age(game.today.get),
                      game.motivationFor(player.club.get), random)

func riskInjury(game: var Game; id: PlayerId; player: var Player; others: Others;
                random: var Random) =
  if not random.isOneIn(105 - player.attributes[injuryProneness] * 90 div 20): return
  let accident = Accident(area: random.pick(Area), isInMatch: true)
  let exchange = game.injure(id, player, accident, others, random)
  if exchange.isSome: game.players[exchange.get.player].ability = exchange.get.ability

func takePart(week: var UnseenWeek; game: var Game; place: int; id: PlayerId; random: var Random) =
  ## Let somebody play, with all that follows from it.
  var player = game.players[id]
  let afternoon = game.play(week.club, player, random)
  player.season.add afternoon
  player.domesticSeason.add afternoon
  week.habits[place].noteRating(player, forClub, afternoon.rating)
  player.clubAdaptation.adapt(game.clubs[week.club].personality, game.liking(id, week.club),
                              afternoon.rating, random)
  player.changeMood(game, week.club, afternoon.points, random)
  player.settle
  player.condition = 100 * player.attributes[stamina] + 7000 + random.swing(500)
  game.riskInjury(id, player, week.others, random)
  game.players[id] = player
  week.hasPlayed[place] = true
  if player.positions[goalkeeper] > 0: inc week.keepers else: inc week.outfielders

func stayAway(week: var UnseenWeek; game: var Game; place: int; id: PlayerId; random: var Random) =
  ## Whoever is not in the team gets a middling form.
  template player: untyped = game.players[id]
  let rating = random.below(3) + 7 - random.below(4)
  week.habits[place].noteRating(player, forClub, rating)
  if player.daysInjured == 0: player.loseTouch

func passWeek*(game: var Game; week: var UnseenWeek; random: var Random) =
  ## Let chance ask players of the squad one after the other. So some can be asked, and left out,
  ## more than once.
  let size = game.clubs[week.club].squadSize
  week.hasPlayed = newSeq[bool](size)
  for attempt in 0 .. 2 * size:
    let place = random.below(size)
    if week.isAbsent(game, place): continue
    let id = game.clubs[week.club].squad[place].get
    if week.isNeeded(game.players[id], random) and
        game.isChosen(week.club, game.players[id], random):
      week.takePart(game, place, id, random)
    else: week.stayAway(game, place, id, random)
