## Somebody at the window who leads a team of the port's own game: goes on from day to day, names
## the team, and watches its matches and stops them now and then.

import std/[deques, options, os, sequtils]
import app/exchange
import sim/[clubs, teams]
import sim/matches/match_plans
import sim/teams/squads
import ui/[letters, match_incidents, page_parts, squad, tactics]
import able_players, own_games
import ui/menus as front_menu
from folders import gameFolder

from sim/random as luck import nil

type Leader* = ref object
  stops: int ## in this match
  hasLooked: bool ## at the ratings, since the match was stopped

const
  usualShirts = 16
  refuseTarget = 5 ## of an offer for a player
  stopTimes = [(firstHalf, 17), (secondHalf, 66)]
  (leaves, comes) = (9, 13) ## shirts

func ownMatches*(world: World; team: ClubId): int =
  ## How many matches of a team have a report.
  world.reports.countIt(it.match.findSide(team).isSome)

func findLed*(world: World): Option[ClubId] =
  ## The team that a person leads, if there is one. They may change it.
  for id, club in world.game.clubs:
    if world.game.isLedByHuman(id): return some(id)
  none(ClubId)

func isAtMenu*(clicker: Clicker): bool =
  ## Is the main menu open? It has the controls of its items and no others.
  let numbers = clicker.exchange.readControls.mapIt(it.number)
  numbers.len == ord(high(MainItem)) + 1 and toSeq(MainItem).allIt(ord(it) in numbers)

func isWatching(clicker: Clicker): bool = clicker.goesOn and not clicker.has(doneTarget)
  ## Is a match going on? Its reports do not stop either, but can be left.

func listNamed(club: Club): seq[PlayerId] =
  result = @[]
  for shirt in 1 .. usualShirts:
    if club.shirts[shirt].wearer.isSome: result.add club.shirts[shirt].wearer.get

proc nameTeam(clicker: Clicker; world: World; team: ClubId): bool =
  ## Give each shirt to the next one in the list who can play, unless that is so already.
  let able = world.listAble(team)
  let count = min(able.len, usualShirts)
  if world.game.clubs[team].listNamed == able[0 ..< count]: return false
  let members = world.game.clubs[team].squadPlayers.toSeq
  for shirt in 0 ..< count:
    clicker.drag(squad.shirtTarget + shirt, squad.shirtBoxTarget + members.find(able[shirt]))
  true

proc changeTeam(clicker: Clicker; world: World; side: MatchSide): bool =
  ## Bring on a substitute if nobody was replaced yet. That is not possible if one of the two is not
  ## there any more.
  template ours: untyped = world.current.match.teams[side]
  if ours.substitutions > 0 or ours.sortOut(leaves, comes).isNone: return false
  if clicker.has(formationTarget):
    clicker.drag(tactics.shirtTarget + leaves - 1, tactics.shirtTarget + comes - 1)
  elif clicker.has(tacticsTargets[side]): clicker.click(tacticsTargets[side])
  else: return false
  true

proc watch(leader: Leader; clicker: Clicker; match: Match) =
  ## Stop a match that goes on when it is time for it.
  if match.minute == 0: leader.stops = 0
  leader.hasLooked = false
  if leader.stops < stopTimes.len and (match.period, match.minute) >= stopTimes[leader.stops]:
    inc leader.stops
    clicker.press

proc playMatch(leader: Leader; clicker: Clicker; world: World; team: ClubId): bool =
  ## Do what a match of the team needs. Returns false if that is nothing special.
  let side = world.current.match.findSide(team)
  if side.isNone: return false
  let isTeamPage = world.current.match.minute == 0 and
    clicker.has(squad.shirtTarget + usualShirts - 1)
  if isTeamPage: return clicker.nameTeam(world, team)
  let isStopped = clicker.has(ord(ratingsView)) and clicker.has(doneTarget)
  if isStopped and not leader.hasLooked:
    leader.hasLooked = true
    clicker.click(ord(ratingsView))
    return true
  world.current.match.period == secondHalf and clicker.changeTeam(world, side.get)

proc lead*(leader: Leader; clicker: Clicker; world: World) =
  ## Do what any page asks for: name the team before each match, stop it twice, look at the ratings,
  ## change somebody in the second half, and sell nobody.
  if clicker.isWatching:
    leader.watch(clicker, world.current.match)
    return
  let team = world.findLed
  if team.isSome and leader.playMatch(clicker, world, team.get): return
  if clicker.has(doneTarget): clicker.click(doneTarget)
  elif clicker.has(ord(optionsItem)): clicker.click(ord(goOnItem))
  elif clicker.has(refuseTarget): clicker.click(refuseTarget)
  else: clicker.click(yesTarget)

proc playLeading*(folder: string; words: openArray[string]; clicks: openArray[int];
                  isDone: proc (clicker: Clicker; world: World): bool {.gcsafe.};
                  visits: seq[int] = @[]; gameFolder = gameFolder): Played =
  ## Do these clicks from the first menu on, then lead the team of the only person until this is so,
  ## and close the window. The `visits` are clicks for when the main menu is open the first time.
  let (words, clicks, leader) = (words.toDeque, clicks.toDeque, Leader())
  let autosave = newAutosave(folder / "autosave")
  let left = new seq[int]
  left[] = visits
  proc prepare(clicker: Clicker; world: World) =
    (clicker.words, clicker.numbers, clicker.watchesFast) = (words, clicks, true)
    clicker.decide = proc (clicker: Clicker) =
      if left[].len > 0 and clicker.isAtMenu:
        clicker.numbers = left[].toDeque
        left[].setLen(0)
        clicker.click(clicker.numbers.popFirst)
      elif not clicker.isWatching and isDone(clicker, world): clicker.leave
      else: leader.lead(clicker, world)
  folder.playWith(autosave, luck.Random(state: 1997), prepare, gameFolder = gameFolder)
