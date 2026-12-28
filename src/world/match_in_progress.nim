## The match that is played now. Its rules get all of the game for as long as they work on it, so
## that nothing is copied; everybody else sees it as they have left it.

import std/options
import ../sim/contests
import guests, worlds

proc noteNames(world: World; contest: Contest) =
  ## Write down who wears each shirt, for reports that somebody reads when he is long gone. Guests
  ## are gone as soon as the match is over.
  for side, team in contest.match.teams:
    for shirt, appearance in team.appearances:
      if appearance.wearer.isNone or int(appearance.wearer.get) >= contest.game.players.len:
        continue
      template player: untyped = contest.game.players[appearance.wearer.get]
      world.current.names[side][shirt] = ReportedName(
        firstName: player.firstName, secondName: player.secondName, player: appearance.wearer)

proc lend*(world: World; contest: var Contest) =
  ## Give the rules of a match the game, with the guests of both teams, until it is taken back.
  contest.game = move world.game
  for guest in world.guests: contest.game.seat(guest)
  contest.match = world.current.match
  contest.skills = world.current.skills
  contest.skilledPlaces = world.current.skilledPlaces
  contest.random = world.random

proc takeBack*(world: World; contest: var Contest) =
  ## Get the game back as the match has changed it, unless that was done already.
  if contest.game.players.len == 0: return
  world.noteNames(contest)
  world.current.match = contest.match
  world.current.skills = contest.skills
  world.current.skilledPlaces = contest.skilledPlaces
  world.random = contest.random
  world.game = move contest.game
  world.keepGuests(world.game, world.playerAnnals.len)

template withContest*(world: World; place: Stage; misses: set[OldMistake];
                      contest, action: untyped) =
  ## Let rules work on the match as a `contest`.
  block:
    var contest {.inject.} = Contest(stage: place, mistakes: misses)
    world.lend(contest)
    try: action
    finally: world.takeBack(contest)
