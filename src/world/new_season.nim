## What a world begins a new season with: an empty calendar, and nothing counts any more of what
## players, managers and clubs did in the last one.

import ../sim/[calendar, season_start]
import worlds

proc clearCalendar(world: World) =
  ## Forget what was planned and reported in the last season.
  template game: untyped = world.game
  game.season = game.today.get.year
  game.isCloseSeason = false
  game.daysPlayed = 0
  world.calendar = Calendar()
  world.reports.setLen(0)
  for month in world.trophies.months.mitems:
    for awards in month.mitems:
      for award in awards.mitems: reset award

func clearBooks(club: var Club; formPerMatch: int) =
  ## The last matches at home and away count like those that the form was reckoned from.
  for match in 0 .. high(Form):
    club.homeForm[match] = -formPerMatch
    club.awayForm[match] = -formPerMatch
  club.cancelledFriendlies = 0
  club.borrowedThisSeason = 0
  club.lastSeason = club.thisSeason
  reset club.thisSeason

proc prepareSeason*(world: World) =
  ## Do all of it, but for the squads of countries.
  template game: untyped = world.game
  world.clearCalendar
  for id in game.players.ids:
    game.players[id].beginSeason(world.random)
    reset world.playerAnnals[id].eligibilities
  for manager in game.managers.items.mitems:
    manager.points = 0
    manager.monthPoints = 0
  for id in game.clubs.ids:
    let formPerMatch = game.formPerMatch(id)
    game.clubs[id].beginSeason(formPerMatch)
    game.clubs[id].clearBooks(formPerMatch)
