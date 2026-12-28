## Hold the matches of a day.
##
## First come those that the player sees something of. While the others are played, their results
## appear one by one. Only when all are over do they count for tables, clubs and players.

import std/[options, sequtils]
import ../../sim/[games, teams]
import ../../sim/competitions/fixtures
import ../../sim/teams/squads
import ../../ui/[day_notes, display]
import ../../world/worlds
import ../competitions/[match_results, organizer]
import match_host

type MatchDay* = ref object
  world: World
  display: Display
  host: MatchHost
  organizer: Organizer
  played: seq[Match] ## of today, by their places

template matches(day: MatchDay): seq[Fixture] =
  ## Those of today as they are now.
  day.world.calendar.fixturesOn(day.world.game.today.get)

func isOwn(world: World; match: Fixture): bool =
  ## Does the player see something of it?
  match.isToBeShown or match.teams.anyIt(world.game.isLedByHuman(it))

func hasPlayersOfPerson(world: World; team: ClubId): bool =
  ## Has it players on loan from a club that a person leads?
  for player in world.game.clubs[team].squadPlayers:
    let club = world.game.players[player].club
    if club.isSome and world.game.isLedByHuman(club.get): return true
  false

func canPlayAside(world: World; match: Fixture): bool =
  ## Is it one of which nobody wants to see more than the result?
  not match.isPlayed and not world.isOwn(match) and
    match.teams.allIt(not world.hasPlayersOfPerson(it) and world.game.isPlayed(it))

proc play(day: MatchDay; match: Fixture) =
  ## Play a match from its beginning to its end.
  if day.played.len <= match.place: day.played.setLen(match.place + 1)
  day.played[match.place] = day.host.hold(match)

proc playAnother(day: MatchDay) =
  ## While a match is shown, let the next one that is of interest be played, so that there is a
  ## result to tell from elsewhere.
  for match in day.matches:
    if day.world.canPlayAside(match):
      day.play(match)
      return

proc newMatchDay*(world: World; display: Display; host: MatchHost;
                  organizer: Organizer): MatchDay =
  ## If the matches differ when they are watched, others are played meanwhile.
  result = MatchDay(world: world, display: display, host: host, organizer: organizer)
  let day {.cursor.} = result
  if host.isDifferentWhenWatched: host.playMeanwhile(proc () = day.playAnother)

proc announce(day: MatchDay; match: Fixture; percent: int) =
  ## Show a result, and how many of the matches are over by now.
  let display = day.display
  var names: array[MatchSide, string]
  for side, team in match.teams: names[side] = day.world.game.clubs[team].shortName
  for note in [display.lettering.showResult(names, match.goals),
               display.lettering.showProgress(match.date, percent)]:
    display.addNote(note.page, note.area)

proc playDay*(day: MatchDay) =
  ## Hold all matches of today, and let them count.
  let count = day.matches.len
  for match in day.matches:
    if day.world.isOwn(match): day.play(match)
  for place in 0 ..< count:
    if not day.matches[place].isPlayed: day.play(day.matches[place])
    day.announce(day.matches[place], (place + 1) * 100 div count)
  for match in day.played: day.organizer.settle(day.display, match)
  day.played.setLen(0)
  day.host.forgetDay
