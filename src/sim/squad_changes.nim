## What becomes of the squad of a club when a player comes or goes.

import games, swap_sorting

func takeOffShirt*(club: var Club; player: PlayerId) =
  ## A player is not in the team for the next match any more.
  for shirt in club.shirts.mitems:
    if shirt.wearer == some(player):
      shirt.wearer = none(PlayerId)
      return

func findInSquad(club: Club; player: PlayerId): Option[int] =
  for i in 0 ..< club.squadSize:
    if club.squad[i] == some(player): return some(i)
  none(int)

func leaveSquad*(club: var Club; player: PlayerId) =
  ## The last one of the squad takes the place of a player who leaves.
  let place = club.findInSquad(player)
  if place.isNone: return
  club.squad[place.get] = club.squad[club.squadSize - 1]
  dec club.squadSize

func withdraw*(club: var Club; player: PlayerId; takesShirt: bool) =
  ## Take somebody out of his national team, which needs another one then.
  if takesShirt:
    club.takeOffShirt(player)
    club.leaveSquad(player)
  inc club.missing

func enterSquad*(game: var Game; id: ClubId; player: PlayerId) =
  ## Clubs that are no real ones have no squad, and for a full one the player is forgotten.
  const mostAtFirst = 32 ## while a game is set up
  if id in game.standIns or game.clubs[id].findInSquad(player).isSome: return
  let most = if game.isBeingSetUp: mostAtFirst else: mostSquadPlayers
  if game.clubs[id].squadSize >= most: return
  game.clubs[id].squad[game.clubs[id].squadSize] = some(player)
  inc game.clubs[id].squadSize

func rateSquad*(game: var Game; id: ClubId) =
  ## Work out how good a squad is: from the reputation of its best sixteen, who come first then, and
  ## from that of the club for as many as it does not have.
  const (counted, base, best) = (16, 26, 255)
  if id in game.standIns or game.clubs[id].continent == some(defunct): return
  template club: untyped = game.clubs[id]
  var ranking: seq[tuple[player: PlayerId, reputation: int]]
  for i in 0 ..< club.squadSize:
    let player = club.squad[i].get
    ranking.add (player, game.players[player].reputation)
  ranking.sortBySwapping(proc (one, other: tuple[player: PlayerId, reputation: int]): bool =
    one.reputation > other.reputation)
  for i, place in ranking: club.squad[i] = some(place.player)
  let count = min(ranking.len, counted)
  var sum = (counted - count) * 10 * club.reputation
  for (_, reputation) in ranking[0 ..< count]: sum += reputation + reputation * 3 div 7 - base
  club.squadQuality = clamp(if count == 0: 10 * club.reputation else: sum div counted, 0, best)
