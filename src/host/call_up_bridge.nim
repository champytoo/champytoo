## The page on which a person calls up a player, in the place of the original's.

import std/options
import ../mode/[call_up, national_squads]
import ../sim/[call_ups, games, gatherings, shortlists]
import ../ui/display
import computer, live_game, live_random, national_squads_bridge, partial_game, processor, stand_ins

const callUpPageAt* = 0x4D038'u32

type OriginalAssociation = ref object of Association
  computer: Computer
  associations: LiveAssociations
  team: ClubId ## the country that the page is about

template game(association: OriginalAssociation): untyped = association.associations.game

method readGame(association: OriginalAssociation; player: PlayerId): Game =
  let partial = association.associations.partial
  partial.refreshWithNames(player)
  partial.refreshWithNames(association.team)
  partial.game

method callUp(association: OriginalAssociation; player: PlayerId; task: SquadTask) =
  let associations = association.associations
  let club = association.game.players[player].club
  if club.isSome: associations.partial.refreshLedClub(club.get)
  let youngTeam = association.game.findYoungTeam(association.team)
  var random = association.computer.memory.readRandom
  associations.game.callUpByHand(player, task, youngTeam, random)
  association.computer.memory.writeRandom(random)
  associations.store(@[player], @[association.team, youngTeam.get(association.team)])

method withdraw(association: OriginalAssociation; player: PlayerId; task: SquadTask) =
  association.associations.game.withdraw(player, task)
  association.associations.store(@[player], @[association.team])

method isOnShortlist(association: OriginalAssociation; player: PlayerId): bool =
  association.game.isOnShortlist(player, association.team)

method hasShortlistRoom(association: OriginalAssociation; team: ClubId): bool =
  association.game.clubs[association.team].findFreePlace.isSome

method putOnShortlist(association: OriginalAssociation; player: PlayerId) =
  const importance = 1
  let place = association.game.clubs[association.team].findFreePlace
  association.game.putOnShortlist(association.team, place.get,
                                  ShortlistPlace(player: some(player), importance: importance))
  association.associations.store(@[player], @[association.team])

method takeOffShortlist(association: OriginalAssociation; player: PlayerId) =
  association.game.dropFromShortlist(association.team, player)
  association.associations.store(@[player], @[association.team])

proc showCallUps*(computer: Computer; display: Display; associations: LiveAssociations) =
  ## Take over the page.
  computer.standInFor(callUpPageAt, proc (computer: Computer; registers: Registers): int32 =
    let player = PlayerId(registers.readShort(eax))
    associations.readTeams
    let team = computer.memory.readPlayer(player).nation.get
    let gathering = associations.findGathering(team)
    display.showCallUp(OriginalAssociation(computer: computer, associations: associations,
                                           team: team),
                       player, Gathered(task: gathering.task,
                                        squad: associations.describe(gathering, team))))
