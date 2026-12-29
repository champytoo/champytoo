## How players feel: their morale, whom they like, and how used they are to their team.

import std/options
import ../[clubs, games, players, random, teams]

# --- Morale ---
# How good or bad news changes the morale of a player.

const
  usualMorale* = 10
  mostMorale = 20
  grownUp = 25
  steadyAge = 30

func changeMorale*(player: var Player; change, age: int; motivation: Option[int];
                   random: var Random) =
  ## Raise the morale, or lower it if the change is below 0. The determined do not mind bad news,
  ## good news helps more who is happy anyway, and the young take all harder. `motivation` is that
  ## of the manager, if the computer leads the club: a good one makes it better either way.
  var change = change
  if change < 0 and player.attributes[determination] > random.below(30): change = 0
  if change > 0 and player.morale < random.below(25): change = 0
  if motivation.isSome: change += motivation.get div 20 - 5
  if change == 0: return
  if age < grownUp: change = (steadyAge - age) * change div 5
  let most = random.upTo(change)
  player.morale = clamp(player.morale + random.upTo(most), 1, mostMorale)

func nerve*(player: Player; stress: int): int =
  ## How ready he is for a match, from 1 to 20. The greater the stress, which is at most 20, the
  ## more it is about how he bears great matches, and the less about his morale.
  (player.attributes[bigOccasion] * (3 * stress + 20) + player.morale * (80 - 3 * stress)) div 100

# --- Likings ---
# Whom players like for no reason.

const
  moods = 20
  favorite = 20

func liking*(game: Game; id: PlayerId; club: ClubId; strangersAtHome = false): int =
  ## How much a player likes a team, from -39 to 20. Teams from elsewhere are liked less.
  ## For `strangersAtHome` see `isFromElsewhere`.
  template player: untyped = game.players[id]
  result = 0
  if game.isFromElsewhere(club, player, strangersAtHome):
    result = -((player.aging * int(id)) mod moods)
  if game.isNational(club) or not game.isPlayed(club): return
  let (mood, clubMood) = (player.aging mod moods, game.clubs[club].personality mod moods)
  if mood == clubMood: result += favorite
  elif mood == moods - clubMood: result -= favorite

# --- Settling ---
# How used players are to their team.

const
  mostSettled = 100
  patience = 35

func adapt*(adaptation: var int; personality, liking, rating: int; random: var Random) =
  ## A player gets used to a team, faster the better he plays: what he is used to goes down to its
  ## personality, and stays there. Below 0 it starts again from the top.
  let before = adaptation
  adaptation -= (liking + patience) div (random.below(11 - rating) + 2)
  if personality in adaptation + 1 .. before: adaptation = personality
  if adaptation < 0: adaptation += personalities

func settle*(player: var Player) = player.settled = min(mostSettled, player.settled + 5)
  ## Whoever plays feels at home.

func loseTouch*(player: var Player) =
  ## Whoever does not play feels it less and less.
  player.settled = max(-mostSettled, player.settled - max(player.settled div 25 + 1, 1))
