## The page on which a person calls up a player, in the place of the original's. The original still
## keeps the short lists.

import std/options
import ../mode/call_up
import ../sim/[call_ups, games, gatherings]
import ../ui/display
import computer, live_game, live_random, national_squads_bridge, partial_game, processor, stand_ins

const
  callUpPageAt* = 0x4D038'u32
  findOnShortlistAt = 0x7FEBC'u32
  addToShortlistAt = 0x7FC1C'u32
  removeFromShortlistAt = 0x7FCB8'u32
  nobody = -1

type OriginalAssociation = ref object of Association
  computer: Computer
  associations: Associations
  team: ClubId ## the country that the page is about

template game(association: OriginalAssociation): untyped = association.associations.game

proc findOnShortlist(association: OriginalAssociation; player: int): int =
  ## His place, or the first free one if it is about nobody; below 0 if there is none.
  int(cast[int8](association.computer.call(
    findOnShortlistAt, {eax: int(association.team), edx: player}) and 0xFF))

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
  associations.store([player], [association.team, youngTeam.get(association.team)])

method withdraw(association: OriginalAssociation; player: PlayerId; task: SquadTask) =
  association.associations.game.withdraw(player, task)
  association.associations.store([player], [association.team])

method isOnShortlist(association: OriginalAssociation; player: PlayerId): bool =
  association.findOnShortlist(int(player)) >= 0

method hasShortlistRoom(association: OriginalAssociation; team: ClubId): bool =
  association.findOnShortlist(nobody) >= 0

method putOnShortlist(association: OriginalAssociation; player: PlayerId) =
  const (insteadOfNobody, importance) = (-1, 1)
  association.computer.call(addToShortlistAt,
    {eax: int(association.team), edx: int(player), ebx: insteadOfNobody, ecx: importance},
    association.findOnShortlist(nobody))

method takeOffShortlist(association: OriginalAssociation; player: PlayerId) =
  association.computer.call(removeFromShortlistAt,
                            {eax: int(association.team), edx: int(player), ebx: 0})

proc showCallUps*(computer: Computer; display: Display; associations: Associations) =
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
