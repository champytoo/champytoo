## What a season was like for all players together, before each of them gets better or worse.

import ../[games, teams]
import ../transfers/shortlists

func averageRating*(players: List[PlayerId, Player]; before: int): int =
  ## What a player got for a match on average, in hundredths. It counts as usual in the next season.
  ## If nobody has played, what was usual `before` still is.
  var games, points: int
  for player in players.items:
    for season in [player.domesticSeason, player.europeanSeason, player.nationalSeason]:
      games += season.games
      points += season.ratingSum
  if games > 0: 100 * points div games else: before

func forgetWishes*(game: var Game) =
  ## Clubs that the computer leads look for players anew, and no player minds any more what his club
  ## has refused.
  for team in game.clubs.ids:
    if not game.isLedByHuman(team): game.clearShortlist(team)
  for player in game.players.items.mitems: player.refusedOffer = 0
