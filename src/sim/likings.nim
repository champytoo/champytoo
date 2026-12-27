## Whom players like for no reason.

import duties, games, teams

const
  moods = 20
  favorite = 20

func liking*(game: Game; id: PlayerId; club: ClubId): int =
  ## How much a player likes a team, from -39 to 20. Teams from elsewhere are liked less.
  let player {.cursor.} = game.players[id]
  if game.isFromElsewhere(club, player): result = -((player.aging * int(id)) mod moods)
  if game.isNational(club) or not game.isPlayed(club): return
  let (mood, clubMood) = (player.aging mod moods, game.clubs[club].whim mod moods)
  if mood == clubMood: result += favorite
  elif mood == moods - clubMood: result -= favorite
