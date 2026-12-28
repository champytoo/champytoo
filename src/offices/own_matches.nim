## Hold the matches of a day.
##
## First come those that the player sees something of. While the others are played, their results
## appear one by one. Only when all are over do they count for tables, clubs and players.

import std/[options, sequtils]
import ../sim/[fixtures, games, squads, teams]
import ../ui/[day_notes, display]
import ../world/worlds except Desk
import competition_office, match_results, own_match_day

type OwnMatches* = ref object
  world: World
  display: Display
  day: OwnMatchDay
  competitions: CompetitionOffice
  played: seq[Match] ## of today, by their places

template matches(office: OwnMatches): seq[Fixture] =
  ## Those of today as they are now.
  office.world.calendar.fixturesOn(office.world.game.today.get)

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

proc play(office: OwnMatches; match: Fixture) =
  ## Play a match from its beginning to its end.
  if office.played.len <= match.place: office.played.setLen(match.place + 1)
  office.played[match.place] = office.day.hold(match)

proc playAnother(office: OwnMatches) =
  ## While a match is shown, let the next one that is of interest be played, so that there is a
  ## result to tell from elsewhere.
  for match in office.matches:
    if office.world.canPlayAside(match):
      office.play(match)
      return

proc newMatches*(world: World; display: Display; day: OwnMatchDay;
                 competitions: CompetitionOffice): OwnMatches =
  ## If the matches differ when they are watched, others are played meanwhile.
  result = OwnMatches(world: world, display: display, day: day, competitions: competitions)
  let office {.cursor.} = result
  if day.isDifferentWhenWatched: day.playMeanwhile(proc () = office.playAnother)

proc announce(office: OwnMatches; match: Fixture; percent: int) =
  ## Show a result, and how many of the matches are over by now.
  let display = office.display
  var names: array[MatchSide, string]
  for side, team in match.teams: names[side] = office.world.game.clubs[team].shortName
  for note in [display.lettering.showResult(names, match.goals),
               display.lettering.showProgress(match.date, percent)]:
    display.addNote(note.page, note.area)

proc playDay*(office: OwnMatches) =
  ## Hold all matches of today, and let them count.
  let count = office.matches.len
  for match in office.matches:
    if office.world.isOwn(match): office.play(match)
  for place in 0 ..< count:
    if not office.matches[place].isPlayed: office.play(office.matches[place])
    office.announce(office.matches[place], (place + 1) * 100 div count)
  for match in office.played: office.competitions.settle(office.display, match)
  office.played.setLen(0)
  office.day.forgetDay
