## A world in which something leads nowhere is told from a good one.
##
## Needs nothing of the original.

import std/[options, strutils]
import invented_files, suites
import world/[creation, soundness, worlds]

func findSquad(game: Game): ClubId =
  ## A club with players and a manager.
  for id, club in game.clubs:
    if club.manager.isSome and club.squadSize > 0: return id
  raise newException(KeyError, "there is no such club")

suite "a sound world":
  let world = create(NewWorld(leagues: {england}, random: Random(state: 7),
                              readOfficial: openOfficial(inventedFolder)))
  let division = world.game.leagues[england].divisions[0]
  let team = world.game.findSquad

  template faultWith(place, value: untyped): string =
    ## What is wrong while one thing is different.
    let before = place
    place = value
    let fault = world.findFault
    place = before
    fault

  test "has nothing that leads nowhere":
    check world.findFault == ""
  test "has everybody and everything that something points to":
    template club: untyped = world.game.clubs[team]
    let path = ".game.clubs[" & $team & "]"
    check faultWith(club.manager, some(ManagerId(999))) ==
      path & ".manager: there is no ManagerId 999"
    check faultWith(club.division, some(CompetitionId(-1))) ==
      path & ".division: there is no CompetitionId -1"
    check faultWith(club.squad[0], none(PlayerId)) == path & ".squad: nobody is at 0"
    let gone = some(PlayerId(world.game.players.len))
    check faultWith(club.squad[0], gone) == path & ".squad[0]: there is no PlayerId " & $gone.get
    check faultWith(club.squad[club.squadSize], gone) == "" # behind the squad
    check faultWith(club.squadSize, 99) == path & ".squadSize: it is 99"
    check faultWith(club.captain, 17) == path & ": there is no shirt 17"
    let never = some(Date(year: 1997, month: 13, day: 1))
    check faultWith(world.lastSave, never).startsWith ".lastSave"
  test "has sums that are numbers":
    for sum in [NaN, Inf, -1e300]:
      check faultWith(world.game.clubs[team].cash, sum).endsWith ".cash: it cannot be " & $sum
  test "has a day":
    check faultWith(world.game.today, none(Date)) == ".game.today: it is missing"
  test "has matches of rounds that there are, and their reports":
    let today = world.game.today.get
    world.game.competitions[division].rounds.setLen(1)
    template matches: untyped = world.calendar.days[today.month][today.day].fixtures
    let fixture = Fixture(date: today, competition: division, teams: [team, team], ground: team)
    check faultWith(matches, @[fixture]) == ""
    var late, reported = fixture
    late.round = 99
    reported.report = some(1)
    check faultWith(matches, @[late]).endsWith ".round: there is no round 99"
    check faultWith(matches, @[reported]).endsWith ".report: there is no report 1"
  test "can have reports of players who were made up for the match":
    let gone = PlayerId(world.game.players.len + 5)
    var report: MatchReport
    report.names[homeSide][1].player = some(gone)
    check faultWith(world.reports, @[report]) == ""
    check faultWith(world.formerGuests, @[Guest(id: gone)]) == ""
