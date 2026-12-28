## What a team can learn of players that it may want, and do about them.

import std/options
import ../../sim/games
import ../../sim/transfers/[hindrances, joining, scouts, search, selling, shortlists, worth]
import ../days/everybody except Standing
export games, search

type
  LastSearch* = ref object
    ## What was looked for last, for the next search. It is no part of the game.
    criteria*: Option[Criteria]
  Scouting* = object
    people*: People
    last*: LastSearch
    team*: ClubId ## for whom all is asked and done

func game*(scouting: Scouting): lent Game = scouting.people.world.game

proc look*(scouting: Scouting) =
  ## Get to know what has changed elsewhere, as a page may have changed any club.
  scouting.people.onNewMarket: discard

proc estimateValue*(scouting: Scouting; player: PlayerId): float =
  ## What the team thinks that he is worth, in pounds; 0 if he is free.
  scouting.people.ask: market.estimateWorth(player, WorthOf.asked, some(scouting.team), random)

proc isAvailable*(scouting: Scouting; player: PlayerId): bool =
  ## Can the team have him at all?
  scouting.people.ask:
    market.findRefusal(Enquiry(player: player, buyer: scouting.team), random).isNone

proc wouldCome*(scouting: Scouting; player: PlayerId): bool =
  ## Is he interested?
  scouting.people.ask:
    market.findReluctance(Invitation(player: player, buyer: scouting.team,
      isLoan: market.player(player).transferStatus == forLoan)).isNone

proc advise*(scouting: Scouting; scout: int; player: PlayerId): Option[Advice] =
  ## What one of the scouts says; none if he is against the player.
  scouting.people.ask: market.askScout(scouting.team, scout, player)

proc findStanding*(scouting: Scouting; player: PlayerId): Standing =
  let hindrance = scouting.people.ask:
    market.findHindrance(Approach(player: player, buyer: scouting.team))
  hindrance.toStanding

proc countFunds*(scouting: Scouting): float = scouting.people.ask: market[scouting.team].funds
  ## How much the team can spend.

proc hireScout*(scouting: Scouting; scout: int) =
  ## Put another one in the place of a scout.
  let world = scouting.people.world
  world.game.clubs[scouting.team].scouts[scout] = findScout(world.random)

proc takeOffShortlist*(scouting: Scouting; player: PlayerId) =
  scouting.people.world.game.dropFromShortlist(scouting.team, player)
