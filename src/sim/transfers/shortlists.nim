## The players whom a club may want, which each club keeps a short list of.

import std/options
import ../[bugs, games, random, teams]

func findOnShortlist*(club: Club; id: PlayerId): Option[range[0 .. shortlistSize - 1]] =
  ## The place that a player has there.
  for i, place in club.shortlist: # the first one, if he is there twice
    if place.player == some(id): return some(i)
  none(range[0 .. shortlistSize - 1])

func findFreePlace*(club: Club): Option[range[0 .. shortlistSize - 1]] =
  ## The first place of the list where nobody is.
  for i, place in club.shortlist:
    if place.player.isNone: return some(i)
  none(range[0 .. shortlistSize - 1])

func isOnShortlist*(game: Game; id: PlayerId; club: ClubId): bool =
  game.clubs[club].findOnShortlist(id).isSome

func listSuitors*(game: Game; player: PlayerId): seq[ClubId] =
  ## The clubs that want a player most: those for whom he is the first of their list, then those
  ## for whom he is the second, and so on, until there are enough.
  const (enough, most, places) = (3, 5, 5)
  result = @[]
  for number in 0 ..< places:
    if result.len >= enough: return
    for id, club in game.clubs:
      if result.len < most and club.shortlist[number].player == some(player) and
          not club.isNational:
        result.add id

func countSuitors*(game: Game; id: PlayerId; kept: set[Bug]): int =
  ## How many clubs want a player. His country has a list too, but only to remember whom it may call
  ## up. The original counts it like a club.
  template player: untyped = game.players[id]
  result = player.suitors
  if result > 0 and unsettlingCountries notin kept and game.isOnShortlist(id, player.nation.get):
    dec result

func clearShortlist*(game: var Game; id: ClubId) =
  ## Forget all of them. A player who is there twice was counted as wanted only once.
  for place in game.clubs[id].shortlist.mitems:
    if place.player.isNone: continue
    let player = place.player.get
    place.player = none(PlayerId)
    place.insteadOf = none(PlayerId)
    if game.clubs[id].findOnShortlist(player).isNone: dec game.players[player].suitors

func takeOffShortlist*(game: var Game; id: ClubId; player: PlayerId) =
  ## A computer's club does not want a player any more, or already has made a bid for him.
  let number = game.clubs[id].findOnShortlist(player)
  if number.isNone: return
  # How important he was stays there, but means nothing now.
  let importance = game.clubs[id].shortlist[number.get].importance
  game.clubs[id].shortlist[number.get] = ShortlistPlace(importance: importance)
  game.players[player].suitors = max(0, game.players[player].suitors - 1)

func closeGap(game: var Game; id: ClubId; player: PlayerId) =
  ## The same for a person's club, where those behind him move up.
  let number = game.clubs[id].findOnShortlist(player)
  if number.isNone: return
  template shortlist: untyped = game.clubs[id].shortlist
  for place in number.get ..< shortlist.high: shortlist[place] = shortlist[place + 1]
  shortlist[^1].player = none(PlayerId)
  shortlist[^1].insteadOf = none(PlayerId)
  game.players[player].suitors = max(0, game.players[player].suitors - 1)

func dropFromShortlist*(game: var Game; id: ClubId; player: PlayerId) =
  ## A club has got a player, or does not want him any more.
  if game.isLedByHuman(id): game.closeGap(id, player) else: game.takeOffShortlist(id, player)

func putOnShortlist*(game: var Game; id: ClubId; number: int; place: ShortlistPlace;
                     random: var Random) =
  ## Put a player at a place, from 0.
  let player = place.player.get
  if game.clubs[id].findOnShortlist(player).isNone: inc game.players[player].suitors
  game.clubs[id].shortlist[number] = place
  # The original works out what he is worth now, for nothing but the random number that it takes if
  # little is known of his team, see `countSettled` in `worth.nim`.
  if game.players[player].club == game.minorTeam: discard random.below(26)
