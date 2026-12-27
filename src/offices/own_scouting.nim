## The search for players and the shortlists, straight from the world.

import std/options
import ../mode/[scouting, search]
import ../sim/[hindrances, joining, scouts, search, selling, shortlists, worth]
import doors
import own_people except Standing

type
  LastSearch* = ref object
    ## What was looked for last, for the next search. It is no part of the game.
    criteria*: Option[Criteria]
  OwnScouting = ref object of Scouting
    people: OwnPeople
    last: LastSearch

template ask(scouting: OwnScouting; question: untyped): untyped =
  ## The answer of a rule that only looks at the `market`, but may draw from `random`.
  block:
    let people = scouting.people
    template market: untyped {.inject, used.} = people.market
    template random: untyped {.inject, used.} = people.random
    var answer: typeof(question)
    people.onMarket: answer = question
    answer

method readGame(scouting: OwnScouting): Game =
  let people = scouting.people
  people.onNewMarket: discard # a page may have changed any club
  people.world.game

method estimateValue(scouting: OwnScouting; player: PlayerId): float =
  scouting.ask: market.estimateWorth(player, WorthOf.asked, some(scouting.team), random)

method isAvailable(scouting: OwnScouting; player: PlayerId): bool =
  scouting.ask:
    market.findRefusal(Enquiry(player: player, buyer: scouting.team), random).isNone

method wouldCome(scouting: OwnScouting; player: PlayerId): bool =
  scouting.ask:
    market.findReluctance(Invitation(player: player, buyer: scouting.team,
      isLoan: market.player(player).transferStatus == forLoan)).isNone

method advise(scouting: OwnScouting; scout: int; player: PlayerId): Option[Advice] =
  scouting.ask: market.askScout(scouting.team, scout, player)

method findStanding(scouting: OwnScouting; player: PlayerId): Standing =
  let hindrance = scouting.ask:
    market.findHindrance(Approach(player: player, buyer: scouting.team))
  hindrance.toStanding

method countFunds(scouting: OwnScouting): float = scouting.ask: market[scouting.team].funds

method hireScout(scouting: OwnScouting; scout: int) =
  let world = scouting.people.world
  world.game.clubs[scouting.team].scouts[scout] = findScout(world.random)

method takeOffShortlist(scouting: OwnScouting; player: PlayerId) =
  scouting.people.world.game.dropFromShortlist(scouting.team, player)

method recall(scouting: OwnScouting): Option[Criteria] = scouting.last.criteria

method remember(scouting: OwnScouting; criteria: Criteria) =
  scouting.last.criteria = some(criteria)

proc connect*(doors: Doors; people: OwnPeople; last: LastSearch; keepsWrongAges = false) =
  ## Let the door lead to the search. Whoever is found there is wanted by the team that looks.
  doors.openSearch = proc (team: ClubId; isShortlist: bool) =
    let world = people.world
    world.game.offeredClub = some(team)
    people.display.searchPlayers(OwnScouting(people: people, last: last, team: team), isShortlist,
                                 keepsWrongAges)
    world.game.offeredClub = none(ClubId)
