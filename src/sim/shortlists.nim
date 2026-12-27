## The players whom a club may want, which each club keeps a short list of.

import std/options
import games

func findOnShortlist(club: Club; id: PlayerId): Option[range[0 .. shortlistSize - 1]] =
  for i, place in club.shortlist: # the first one, if he is there twice
    if place.player == some(id): return some(i)

func isOnShortlist*(game: Game; id: PlayerId; club: ClubId): bool =
  game.clubs[club].findOnShortlist(id).isSome

func clearShortlist*(game: var Game; id: ClubId) =
  ## Forget all of them. A player who is there twice was counted as wanted only once.
  for place in game.clubs[id].shortlist.mitems:
    if place.player.isNone: continue
    let player = place.player.get
    place.player = none(PlayerId)
    place.insteadOf = none(PlayerId)
    if game.clubs[id].findOnShortlist(player).isNone: dec game.players[player].suitors

func putOnShortlist*(game: var Game; id: ClubId; number: int; place: ShortlistPlace) =
  ## Put a player at a place, from 0.
  let player = place.player.get
  if game.clubs[id].findOnShortlist(player).isNone: inc game.players[player].suitors
  game.clubs[id].shortlist[number] = place
