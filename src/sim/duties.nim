## Whom a computer manager makes captain, and whom he lets take the set pieces.
##
## Where a person leads the team but leaves the choice to the computer, chance has a say in it.

import std/options
import games, lineups, random, skills, teams

const
  noCaptain = 255 ## where nobody plays
  noTaker = -1
  captainLuck = 8
  takerLuck = 100
  mostStrangeness = 21 ## what it costs to be from another part of the world

type Best = object
  ## The shirt with the highest rating so far, the first one of equals.
  number: Option[int]
  rating: int

func consider(best: var Best; number, rating: int) =
  if best.number.isNone or rating > best.rating: best = Best(number: some(number), rating: rating)

func isFromElsewhere*(game: Game; team: ClubId; player: Player): bool =
  ## Is he from another part of the world than his team? For the first team of a country the
  ## original looks this up in the wrong place, and finds region 0.
  template club: untyped = game.clubs[team]
  let homeRegion = if game.isNational(team) and not club.isUnder21: 0
                   else: game.clubs[club.nation.get].region
  game.clubs[player.nation.get].region != homeRegion

func rateCaptain(game: Game; team: ClubId; player: Player; luck: int): int =
  ## How good a captain he makes: experience, and being at home and settled there.
  let limit = player.highestSkill(player.age(game.today.get), experienceLimit)
  let basis = (8 * player.attributes[influence] + player.morale + player.attributes[consistency] +
      player.settled div 2) div 12
  let strangeness = if game.isFromElsewhere(team, player):
                      mostStrangeness - min(player.attributes[adaptability], limit)
                    else: 0
  min(limit, basis + luck - strangeness)

func ratePenalties(player: Player): int = 10 * player.attributes[shooting] + player.usualLevel

func rateCorners(player: Player): int =
  ## Those who shoot or head well are needed in front of the goal.
  6 * player.attributes[creativity] + 4 * player.attributes[setPieces] -
    5 * player.attributes[shooting] - 5 * player.attributes[heading]

func rateFreeKicks(player: Player): int =
  5 * (player.attributes[shooting] + player.attributes[setPieces] + 2 * (player.usualLevel div 10))

func chooseCaptain*(game: Game; team: ClubId; lineup: var Lineup; random: var Random) =
  ## Make the best of those who play captain.
  let isLucky = game.isLedByHuman(team)
  var best: Best
  for number in lineup.playing:
    let luck = if isLucky: random.below(captainLuck) - random.below(captainLuck) else: 0
    template player: untyped = game.players[lineup.club.shirts[number].wearer.get]
    best.consider(number, game.rateCaptain(team, player, luck))
  lineup.club.captain = best.number.get(noCaptain)
  lineup.club.isCaptainChosen = true

func chooseTakers*(game: Game; team: ClubId; lineup: var Lineup; random: var Random) =
  ## Choose who takes penalties, corners and free kicks.
  let isLucky = game.isLedByHuman(team)
  func luck(random: var Random): int = (if isLucky: random.below(takerLuck) else: 0)
  var penalties, corners, freeKicks: Best
  for number in lineup.playing:
    template player: untyped = game.players[lineup.club.shirts[number].wearer.get]
    penalties.consider(number, player.ratePenalties + random.luck)
    corners.consider(number, player.rateCorners + random.luck)
    freeKicks.consider(number, player.rateFreeKicks + random.luck)
  lineup.club.penalties = penalties.number.get(noTaker)
  lineup.club.corners = corners.number.get(noTaker)
  lineup.club.freeKicks = freeKicks.number.get(noTaker)
  for number in lineup.club.nextPenalties.mitems: number = noTaker
