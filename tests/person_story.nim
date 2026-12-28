## Which teams persons are given in a world, and what becomes of them: their matches, their
## divisions and their jobs. It shows whether something that is to be compared really came up.

import std/[options, sequtils, strformat, strutils]
import host/[live_clubs, live_game]
import original_saves/original_memory
import sim/[games, teams]
import ui/round_names
import world/worlds except Player
import walks

type
  Post* = object
    ## What a person leads.
    club, country: Option[ClubId]
    division: Option[CompetitionId]
  Posts* = seq[Post]

func findTeam(world: World; word: string): ClubId =
  ## `spain.2.5` is the fifth in the second division of Spain now, and `spain.2.-1` its last. All
  ## else is a part of a name, with `_` for a space, and means the best known team that has it.
  template game: untyped = world.game
  let parts = word.split('.')
  if parts.len == 3:
    let division = game.leagues[parseEnum[Country](parts[0])].divisions[parseInt(parts[1]) - 1]
    template lines: untyped = world.campaigns[division].tables[0].lines
    let place = parseInt(parts[2])
    return lines[if place < 0: lines.len + place else: place - 1].club
  let name = word.replace('_', ' ').toLowerAscii
  var best = none(ClubId)
  for id, club in game.clubs.items:
    if name in club.englishLongName.toLowerAscii and not club.isUnder21 and
        (best.isNone or club.reputation > game.clubs[best.get].reputation): best = some(ClubId(id))
  if best.isNone: raise newException(ValueError, "no team is called " & word)
  best.get

proc giveCountry*(memory: OriginalMemory; country: ClubId; id: ManagerId) =
  ## Let a manager lead a country instead of whoever does it now.
  var team = memory.readClub(country)
  if team.manager == some(id): return
  if team.manager.isSome:
    var former = memory.readManager(team.manager.get)
    former.nationalTeam = none(ClubId)
    memory.writeManager(team.manager.get, former)
  team.manager = some(id)
  memory.writeClub(country, team)
  var manager = memory.readManager(id)
  manager.nationalTeam = some(country)
  memory.writeManager(id, manager)

func findFree(game: Game; taken: seq[ManagerId]): ManagerId =
  ## Somebody without a team.
  for id, manager in game.managers.items:
    if manager.club.isNone and manager.nationalTeam.isNone and manager.human.isNone and
        not manager.hasRetired and ManagerId(id) notin taken: return ManagerId(id)
  raise newException(ValueError, "everybody has a team")

proc appointAll*(memory: OriginalMemory; world: World; words: seq[string]) =
  ## Let a person lead each of these teams, or with `Arsenal+England` two of them.
  var taken: seq[ManagerId]
  for number, word in words:
    let names = word.split('+')
    let first = world.findTeam(names[0])
    if world.game.isNational(first) and memory.readClub(first).manager.isNone:
      taken.add world.game.findFree(taken)
      memory.giveCountry(first, taken[^1])
    memory.appoint(first, number)
    if names.len > 1:
      memory.giveCountry(world.findTeam(names[1]), memory.readClub(first).manager.get)

func listPosts*(world: World): Posts =
  result = @[]
  for human in world.game.humans.items:
    let manager = world.game.managers[human.manager]
    let division = if manager.club.isSome: world.game.clubs[manager.club.get].division
                   else: none(CompetitionId)
    result.add Post(club: manager.club, country: manager.nationalTeam, division: division)

func nameOf(world: World; team: Option[ClubId]): string =
  if team.isSome: world.game.clubs[team.get].englishLongName else: "-"

func describe(world: World; post: Post): string =
  result = world.nameOf(post.club)
  if post.division.isSome: result.add " (" & world.game.competitions[post.division.get].name & ")"
  if post.country.isSome: result.add " and " & world.nameOf(post.country)

func tellChanges*(world: World; before: Posts): seq[string] =
  ## Who has another team or division than before.
  result = @[]
  let now = world.listPosts
  for number, post in now:
    if number > before.high: result.add &"person {number + 1} has {world.describe(post)}"
    elif post != before[number]:
      result.add &"person {number + 1}: {world.describe(before[number])} -> {world.describe(post)}"
  if now.len < before.len: result.add &"{before.len - now.len} persons have left"

func tellMatches*(world: World; date: Date): seq[string] =
  ## The matches that persons had on a day.
  result = @[]
  for fixture in world.calendar.fixturesOn(date):
    if not fixture.isPlayed: continue
    let isLed = [homeSide, awaySide].mapIt(world.game.isLedByHuman(fixture.teams[it]))
    if true notin isLed: continue
    let round = world.game.nameRound(fixture.competition, fixture.round, fullForm)
    let decision = if fixture.decision == undecided: "" else: &", {fixture.decision}"
    result.add &"{round}: {world.nameOf(some(fixture.teams[homeSide]))} " &
      &"{fixture.goals[homeSide]}-{fixture.goals[awaySide]} " &
      &"{world.nameOf(some(fixture.teams[awaySide]))}{decision}" &
      (if false in isLed: "" else: ", between persons")
