## Who holds the World Cups and the European Championships: first the countries of the original's
## list, and then others that are drawn.
##
## Needs nothing of the original.

import std/[options, sequtils]
import io/official_files
import sim/[games, random]
import sim/countries/tournament_hosts
import sim/teams/team_names
import world/[creation, worlds]
import invented_files, suites

const
  draws = 300
  country = "Denmark"
  otherContinent = "Australia"
  seats = 40000

suite "hosts of tournaments":
  test "are planned until 2026":
    check findPlannedHost(2002, isWorldCup = true) == some("Japan")
    check findPlannedHost(2026, isWorldCup = true) == some("Mexico")
    check findPlannedHost(2030, isWorldCup = true).isNone
    check findPlannedHost(2024, isWorldCup = false) == some("Portugal")
    check findPlannedHost(2028, isWorldCup = false).isNone

  test "are then drawn from those with large grounds, but not from the last three":
    let world = create(NewWorld(leagues: {england}, random: Random(state: 1997),
                                readOfficial: openOfficial(inventedFolder)))
    template game: untyped = world.game
    for name in [country, otherContinent]:
      let nation = game.findTeam(name).get
      for id, club in game.clubs.items.mpairs:
        if club.nation == some(nation): club.seats = seats
    var random = Random(state: 1)
    for isWorldCup in [true, false]:
      let planned = listPlannedHosts(isWorldCup).mapIt(game.findTeam(it).get)
      let past = @[planned[^1], planned[^2], planned[^3], planned[0]]
      var hosts: seq[ClubId]
      for _ in 1 .. draws: hosts.add game.drawHost(isWorldCup, planned, past, random)
      check past[0 .. 2].allIt(it notin hosts)
      check planned[0] in hosts
      check game.findTeam(country).get in hosts
      check (game.findTeam(otherContinent).get in hosts) == isWorldCup
