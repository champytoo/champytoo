## Somebody who leads teams through their matches in the hosted game and in a world at once: names
## the teams, looks at the reports, changes players, and answers all questions.

import std/[options, random, sequtils]
import host/[computer, input]
import sim/matches/contests
import sim/teams/squads
import ui/[match_report, squad, tactics]
import world/[guests, worlds]
import able_players, pairs, world_days
from player import click, computer, controlNumbers, doneControl, drag, dragTo, has, isDraggable,
                   wait

type
  Sight* = enum
    ## What can be met on the way.
    teamNamed, teamRefused, questionAsked, matchStopped, playerReplaced, tacticsSeen, reportSeen
  Leader* = ref object
    days: WorldDays
    luck: Rand
    refusals: int ## of the team that is named now
    seen*: set[Sight]

const
  mostSteps = 3000
  careless = 2 ## so often a team is named without a look at who can play
  (yesControl, noControl) = (1, 0)
  pitchSide = (320, 240)
  corner = (x: 638, y: 478) ## where nothing can be clicked
  firstSubstitute = lineupSize ## in a list that begins with 0
  mostOnPitch = 3 ## that one visit to the tactics page brings on
  speedUp = uint16(' ')

proc newLeader*(days: WorldDays; seed: int): Leader = Leader(days: days, luck: initRand(seed))

proc isOneIn(leader: Leader; count: int): bool = leader.luck.rand(count - 1) == 0

proc findTeam(leader: Leader; pages: Pair): ClubId =
  ## Whose page is open: that of the first player in the list.
  let world = leader.days.world
  let first = pages.readPlayer(squad.nameTarget)
  for team in world.current.match.teams:
    if first in world.game.clubs[team.club.get].squadPlayers.toSeq: return team.club.get
  raise newException(Mismatch, "a page of a team that does not play")

func putGoalkeeperFirst(world: World; chosen: var seq[PlayerId]) =
  ## Or there would be more goals than the original can count.
  for i, id in chosen:
    let isGoalkeeper = if world.isGuest(id): world.findGuest(id).player.isGoalkeeper
                       else: world.game.players[id].isGoalkeeper
    if isGoalkeeper:
      swap(chosen[0], chosen[i])
      return

proc choose(leader: Leader; team: ClubId): seq[PlayerId] =
  ## Whom to name. At first there may be some who cannot play.
  let world = leader.days.world
  result = if leader.refusals < careless: world.game.clubs[team].squadPlayers.toSeq
           else: world.listAble(team)
  leader.luck.shuffle(result)
  world.putGoalkeeperFirst(result)
  result.setLen(min(result.len, shirtCount))

proc nameTeam(leader: Leader; pages: Pair; where: string) =
  ## Give each shirt to somebody, and take away those that are left.
  let team = leader.findTeam(pages)
  let chosen = leader.choose(team)
  template club: untyped = leader.days.world.game.clubs[team]
  let members = club.squadPlayers.toSeq
  for shirt, member in chosen:
    if not pages.original.has(squad.shirtTarget + shirt): break
    pages.act(where & ", shirt " & $(shirt + 1), proc (player: player.Player) =
      player.drag(squad.shirtTarget + shirt, squad.shirtBoxTarget + members.find(member)))
  for place, member in members:
    if member in chosen or club.findShirt(member).isNone: continue
    pages.act(where & ", no shirt for " & $place, proc (player: player.Player) =
      player.dragTo(squad.shirtBoxTarget + place, corner.x, corner.y))
  leader.seen.incl(if leader.refusals == 0: teamNamed else: teamRefused)
  inc leader.refusals
  pages.press(doneControl, where)

proc bringOn(leader: Leader; pages: Pair; where: string) =
  ## Drag a substitute onto somebody who plays, and perhaps back again.
  let going = leader.luck.rand(lineupSize - 1)
  let coming = firstSubstitute + leader.luck.rand(4)
  if not (pages.original.isDraggable(going) and pages.original.isDraggable(coming)): return
  pages.act(where & ", " & $(coming + 1) & " for " & $(going + 1), proc (player: player.Player) =
    player.drag(tactics.shirtTarget + going, tactics.shirtTarget + coming))
  leader.seen.incl playerReplaced

proc changeTactics(leader: Leader; pages: Pair; where: string) =
  ## On the page of tactics.
  leader.seen.incl tacticsSeen
  for i in 1 .. leader.luck.rand(mostOnPitch):
    if pages.original.has(formationTarget): leader.bringOn(pages, where)
  pages.press(doneControl, where)

proc readReport(leader: Leader; pages: Pair; where: string) =
  ## Look at something in a report, or leave it.
  leader.seen.incl reportSeen
  let views = ReportView.toSeq.mapIt(ord(it)) & tacticsTargets.toSeq
  let next = views.filterIt(pages.original.has(it))
  pages.press(if next.len == 0 or leader.isOneIn(2): doneControl else: leader.luck.sample(next),
              where)

proc watch(leader: Leader; pages: Pair; where: string) =
  ## Let a match go on, faster than usual, and stop it at times.
  if leader.isOneIn(12):
    leader.seen.incl matchStopped
    pages.act(where & ", a stop", proc (player: player.Player) =
      player.click(pitchSide[0], pitchSide[1]))
  else:
    let isFaster = leader.isOneIn(6)
    pages.act(where & (if isFaster: ", at another speed" else: ""), proc (player: player.Player) =
      if isFaster: player.computer.input.pressKey(speedUp)
      player.wait)

proc answer(leader: Leader; pages: Pair; where: string) =
  ## Do the next thing.
  let numbers = pages.original.controlNumbers
  if yesControl notin numbers or numbers.len > 2: discard
  else: leader.refusals = 0 # the match is about to begin, or was refused by the person
  if pages.original.isDraggable(squad.shirtTarget): leader.nameTeam(pages, where)
  elif formationTarget in numbers: leader.changeTactics(pages, where)
  elif doneControl in numbers and numbers.len > 1: leader.readReport(pages, where)
  elif doneControl in numbers: pages.press(doneControl, where)
  elif yesControl in numbers:
    leader.seen.incl questionAsked
    pages.press(if leader.isOneIn(4): noControl else: yesControl, where)
  else: leader.watch(pages, where)

proc lead*(leader: Leader; pages: Pair; where: string) =
  ## Go on until all matches of the day are over.
  var steps = 0
  while pages.original.answer[].isNone:
    inc steps
    if steps > mostSteps: raise newException(Mismatch, where & ": it does not end")
    leader.answer(pages, where & ", step " & $steps)
