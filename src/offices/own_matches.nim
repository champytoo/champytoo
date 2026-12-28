## All matches of a day in a world, one after the other.

import std/options
import ../mode/[competition_office, day_matches, match_results]
import ../sim/[games, squads, teams]
import ../ui/[day_notes, display]
import ../world/worlds
import own_backstage, own_match_day

type
  OwnMatches* = ref object of MatchOffice
    world: World
    display: Display
    day: OwnMatchDay
    competitions: CompetitionOffice
    played: seq[Match] ## of today, by their places
    over: Option[tuple[stage: day_matches.Stage, place: int]] ## what `play` or `settle` has done

proc newMatches*(world: World; display: Display; day: OwnMatchDay;
                 competitions: CompetitionOffice): OwnMatches =
  ## If the matches differ when they are watched, others are played meanwhile.
  result = OwnMatches(world: world, display: display, day: day, competitions: competitions)
  if not day.isDifferentWhenWatched: return
  let office {.cursor.} = result
  OwnBackstage(day.backstage).playNext = proc () = office.playAnother

method listMatches(office: OwnMatches): seq[Fixture] =
  office.world.calendar.fixturesOn(office.world.game.today.get)

method isLedByPerson(office: OwnMatches; team: ClubId): bool = office.world.game.isLedByHuman(team)

method playAtOnce(office: OwnMatches; place: int) =
  if office.played.len <= place: office.played.setLen(place + 1)
  office.played[place] = office.day.hold(office.listMatches[place])

method play(office: OwnMatches; place: int; stage: day_matches.Stage) =
  office.playAtOnce(place)
  office.over = some((stage, place))

method hasPlayersOfPerson(office: OwnMatches; team: ClubId): bool =
  template game: untyped = office.world.game
  for player in game.clubs[team].squadPlayers:
    let club = game.players[player].club
    if club.isSome and game.isLedByHuman(club.get): return true
  false

method isInPlayedLeague(office: OwnMatches; team: ClubId): bool = office.world.game.isPlayed(team)

method settle(office: OwnMatches; place: int) =
  office.competitions.settle(office.display, office.played[place])
  office.over = some((aftermath, place))

method announce(office: OwnMatches; match: Fixture; percent: int) =
  let display = office.display
  var names: array[MatchSide, string]
  for side, team in match.teams: names[side] = office.world.game.clubs[team].shortName
  for note in [display.lettering.showResult(names, match.goals),
               display.lettering.showProgress(match.date, percent)]:
    display.addNote(note.page, note.area)

method fileReport(office: OwnMatches; match: Fixture) = discard # it was filed when it was over

method finish(office: OwnMatches) =
  office.played.setLen(0)
  office.day.forgetDay

proc playDay*(office: OwnMatches) =
  ## Hold all matches of today, and let them count.
  office.over.reset
  office.open
  while office.over.isSome:
    let (stage, place) = office.over.get
    office.over.reset
    office.goOn(stage, place)
