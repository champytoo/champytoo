## Rules that work on a game look for everybody in the list of its players, also for the guests of
## `guests.nim`, who are not there. They get a seat behind the others for as long as that takes.

import worlds

func seat*(game: var Game; guest: Guest) =
  ## Put a guest behind all others in the list of a game.
  if game.players.len <= int(guest.id): game.players.items.setLen(int(guest.id) + 1)
  game.players[guest.id] = guest.player

func seatGuests*(world: World; game: var Game) =
  ## Put all there who are guests now.
  for guest in world.guests: game.seat(guest)

func keepGuests*(world: World; game: var Game) =
  ## Note what has changed of the guests in the list of a game, and take them off it.
  if world.guests.len == 0: return
  for guest in world.guests.mitems:
    if int(guest.id) < game.players.len: guest.player = game.players[guest.id]
  game.players.items.setLen(world.playerAnnals.len)
