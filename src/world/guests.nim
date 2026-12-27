## Players who are made up for a team that has too few, for a match or for a look at the team. They
## are not in the list of all players.

import std/[options, sequtils]
import ../sim/[new_names, new_players, squad_filling, squads]
import worlds

const
  mostGuests = 40 ## of one team
  lowPrice = 1.0

type CanPlay* = proc (game: Game; player: PlayerId): bool {.noSideEffect, gcsafe.}
  ## Can somebody play in the match that a team is filled up for?

func isGuest*(world: World; player: PlayerId): bool = int(player) >= world.playerAnnals.len
  ## Guests come after all others, and have no past.

func findGuest*(world: World; player: PlayerId): Guest =
  for guest in world.guests:
    if guest.id == player: return guest
  raise newException(KeyError, "nobody was made up with the number " & $int(player))

func hasLeft*(world: World; player: PlayerId): bool =
  ## Was he made up for a team that has only its own players again?
  world.isGuest(player) and not world.guests.anyIt(it.id == player)

func seat*(game: var Game; guest: Guest) =
  ## Put a guest behind all others in the list of a game.
  if game.players.len <= int(guest.id): game.players.items.setLen(int(guest.id) + 1)
  game.players[guest.id] = guest.player

func seatPlayer*(world: World; game: var Game; player: PlayerId) =
  ## Put this player there, unless he is in the list anyway.
  if world.isGuest(player): game.seat(world.findGuest(player))

func seatTeam*(world: World; game: var Game; team: ClubId) =
  ## Put those there who wear the shirts of a team.
  for shirt in game.clubs[team].shirts:
    if shirt.wearer.isSome: world.seatPlayer(game, shirt.wearer.get)

func keepGuests*(world: World; game: var Game; count: int) =
  ## Note what has changed of the guests in the list of a game, and take them off it, so that
  ## `count` players are left.
  for guest in world.guests.mitems:
    if int(guest.id) < game.players.len: guest.player = game.players[guest.id]
  game.players.items.setLen(count)

func toKnownName*(name: SharedName): KnownName =
  ## A name of the book, as the rules for new names want it.
  let kind = case name.holder
             of firstNames: firstName
             of familyNames: familyName
             of competitions, clubs, nations, places: otherName
  let nation = if name.owner >= 0: some(ClubId(name.owner)) else: none(ClubId)
  KnownName(kind: kind, nation: nation, people: name.uses)

func listHomes*(game: Game): seq[Home] =
  ## Where each country is. Clubs are in the list too, but nobody asks for those.
  for club in game.clubs.items:
    result.add Home(region: club.region, continent: ord(club.continent.get(defunct)))

func findSpareIds(world: World): seq[PlayerId] =
  ## Numbers for new guests.
  var next = world.game.players.len
  while result.len < mostGuests:
    if not world.guests.anyIt(int(it.id) == next): result.add PlayerId(next)
    inc next

func canPlayAny(game: Game; player: PlayerId): bool = game.players[player].daysInjured == 0

func fillUpTeam*(world: World; id: ClubId; canPlay: CanPlay = canPlayAny) =
  ## Let guests come to a team, if it has too few players, until they are sent away.
  if id in world.filledTeams: return
  template game: untyped = world.game
  let count = game.players.len
  let surroundings = Surroundings(
    names: world.names.names.map(toKnownName), homes: game.listHomes, playerCount: count,
    spell: proc (place: int): string = world.names.names[place].text)
  var filling = Filling(club: id, spareIds: world.findSpareIds)
  game.players.items.setLen(int(filling.spareIds[^1]) + 1)
  game.fillSquad(filling, surroundings)
  game.fillTeam(filling, proc (player: PlayerId): bool = game.canPlay(player), surroundings)
  for newcomer in filling.newPlayers:
    var player = game.players[newcomer.id]
    player.firstName = surroundings.spell(newcomer.firstName)
    player.secondName = surroundings.spell(newcomer.familyName)
    if int(newcomer.id) == count: # the original means everybody, but only finds the first one
      (player.askingPrice, player.isPriceFixed) = (lowPrice, true)
    world.guests.add Guest(id: newcomer.id, player: player)
  game.players.items.setLen(count)
  world.filledTeams.add id

func sendGuestsAway*(world: World; id: ClubId) =
  ## Let a team have only its own players again.
  if id notin world.filledTeams: return
  let leaving = world.game.sendGuestsAway(id, world.game.players.len)
  world.guests.keepItIf(it.id notin leaving)
  world.filledTeams.keepItIf(it != id)

func sendGuestsAway*(world: World) =
  ## Let all teams have only their own players again.
  let teams = world.filledTeams
  for team in teams: world.sendGuestsAway(team)

func forgetGuests*(world: World) =
  ## Let nothing lead to a guest any more. When he is gone, the number that he had can still be in
  ## or behind the squad that he was in, and on a shirt. In the reports of his matches it leads to
  ## nobody already, as they compare the names.
  template forget(player: var Option[PlayerId]) =
    if player.isSome and world.isGuest(player.get): player = none(PlayerId)
  world.sendGuestsAway
  for id in world.game.clubs.ids:
    discard world.game.sendGuestsAway(id, world.game.players.len)
    for member in world.game.clubs[id].squad.mitems: member.forget
    for shirt in world.game.clubs[id].shirts.mitems: shirt.wearer.forget
