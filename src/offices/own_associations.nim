## The national squads of a world.

import std/options
import ../mode/[call_up, national_squads]
import ../sim/[fixtures, national_squads as squads, season_start]
import ../ui/national_squads as squad_words
import ../world/bookkeeping
import own_people

type OwnAssociations = ref object of Associations
  world: World

method game(associations: OwnAssociations): var Game = associations.world.game

method random(associations: OwnAssociations): var Random = associations.world.random

method fixturesOn(associations: OwnAssociations): FixturesOn = associations.world.fixturesOn

method listPlayers(associations: OwnAssociations; country: ClubId): seq[PlayerId] =
  result = @[]
  for id, player in associations.world.game.players:
    if player.nation == some(country): result.add id

method look(associations: OwnAssociations; players: seq[PlayerId]) = discard
  ## Everything is where it belongs.

method store(associations: OwnAssociations; players: seq[PlayerId]; teams: seq[ClubId]) = discard

method readNames(associations: OwnAssociations; team: ClubId; players: seq[PlayerId]) = discard

method describe(associations: OwnAssociations; gathering: Gathering; team: ClubId): string =
  associations.world.game.describe(gathering, team)

method lookAt(associations: OwnAssociations; club: ClubId) = discard

proc newAssociations*(people: OwnPeople): Associations =
  OwnAssociations(world: people.world, display: people.display,
                  keepsWrongDay: wrongDayForUnder21 in people.mistakes)

proc letCountriesNameSquads*(people: OwnPeople) =
  ## Let the managers of all countries call up whom they need.
  discard people.newAssociations.visitCountries(onlyChecks = false)

proc haveAllNamedSquads*(people: OwnPeople): bool =
  ## Do all persons have the squads that they need by now? Those who do not hear of it.
  people.newAssociations.visitCountries(onlyChecks = true)

proc letPersonCallUp*(people: OwnPeople; player: PlayerId) =
  ## Show the page on which the person who leads the country of a player calls him up.
  people.newAssociations.showCallUp(player)

proc nameFirstSquads*(people: OwnPeople) =
  ## Let countries that need no person for it call up a squad before the season. Nobody is told.
  const daysToFirstMatch = 10 ## as they see it
  let associations = people.newAssociations
  for id in people.world.game.clubs.ids:
    if people.world.game.callsUpAtOnce(id):
      associations.callUp(Matches(team: id, country: id, count: 1, days: daysToFirstMatch),
                          squad = "")
