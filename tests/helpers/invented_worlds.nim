## Worlds, matches and files of the invented game, for tests that need nothing of the original.

import std/[options, sequtils, strutils]
import displays, folders
import ../invented/invented_game
import io/[databases, game_files]
import play/doors
import play/days/[everybody, football_year]
import sim/managers/[manager_tables, manager_years]
import sim/matches/[contests, course, crowds, match_ratings]
import sim/teams/[selection, team_sheets]
import ui/lettering
import world/[creation, jobs, worlds]

export creation, worlds

# --- Invented files ---
# The files of an invented game, for tests that need nothing of the original.

var written = "" ## where they are, once they are written

proc makeInventedFolder*(): string =
  if written == "":
    written = newFolder()
    written.writeInventedGame(seed = 1)
  written

template inventedFolder*: string = makeInventedFolder()
  ## It is only made if a test asks for it, as each run of the program would have to wait for it.

func repeatRecords*(data: string; count: int): string =
  ## A database with so many records, more than the count in the file can say. They are those of
  ## another one, again and again.
  const (countAt, highestCount) = (6, "\xFF\x7F") ## before the first record, and what it says
  let database = data.readDatabase
  var fewer = database
  fewer.delete(0)
  let size = data.len - fewer.contents.len
  let start = data.len - database.len * size
  result = data[0 ..< start]
  for i, digit in highestCount: result[start - countAt + i] = digit
  for i in 0 ..< count:
    let record = start + (i mod database.len) * size
    result.add data[record ..< record + size]

# --- Invented worlds ---
# Worlds of the invented game that tests begin with. ChampyToo makes them alone, so these tests need
# nothing of the original.

const
  usualLuck = Random(state: 1997)
  names = ["Ada Lovelace", "Charles Babbage", "Grace Hopper"]

proc newInventedWorld*(leagues = {england}; luck = usualLuck; kept: set[Bug] = {}): World =
  ## A new game, before its first day.
  create(NewWorld(leagues: leagues, random: luck, readOfficial: openOfficial(inventedFolder),
                  kept: kept))

func clubsOf*(world: World; division: FamousCompetition): seq[ClubId] =
  ## The clubs of a league.
  let id = world.game.famous[division]
  world.game.clubs.ids.toSeq.filterIt(world.game.clubs[it].division == some(id))

proc letJoin*(world: World; team: ClubId; name = names[0]) =
  ## Let one more person lead a team.
  let words = name.split(' ')
  world.join(team, world.game.newManager(team, words[0], words[1]), News())

proc newYear*(world: World): WorldYear =
  ## The days of a world, of which nobody sees anything.
  let doors = newDoors()
  doors.enterHallOfFame = proc (people: seq[BestManager]) = discard
  newPeople(world, newQuietDisplay(readGameFonts().measure)).newWorldYear(doors)

proc playUntil*(year: WorldYear; isDone: proc (step: DayStep): bool) =
  ## Let the days go by until this is so before a step. Nobody is there for menus and saves.
  while not isDone(year.nextStep.get):
    let step = year.nextStep.get
    try: year.perform(step)
    except UnfinishedStep: discard
    year.goOn(step)

proc newWorldOn*(day: Date): World =
  ## A game that has gone on by itself, as if it had been saved in the main menu of this day: its
  ## morning is over.
  result = newInventedWorld()
  let (world, year) = (result, result.newYear)
  year.goOnAfterStart(isSavedGame = false)
  year.playUntil(proc (step: DayStep): bool =
    step == clubsLookForPlayers and world.game.today.get == day)
  year.perform(clubsLookForPlayers)

proc newSharedWorld*(): World =
  ## Three persons lead clubs of the Premier League, and the main menu is open on the first day.
  result = newInventedWorld()
  let clubs = result.clubsOf(englishPremier)
  for i, name in names: result.letJoin(clubs[i], name)
  let year = result.newYear
  year.goOnAfterStart(isSavedGame = false)
  year.playUntil(proc (step: DayStep): bool = step == menuOpens)

# --- Made up contests ---
# A match between two clubs of an invented game, for rules that need one.

proc newWorld*(): World =
  ## A new game with the leagues of England.
  create(NewWorld(leagues: {england}, random: Random(state: 1997),
                  readOfficial: openOfficial(inventedFolder)))

proc newContest*(mistakes: set[OldMistake]; luck = 1): Contest =
  ## The first two clubs of the Premier League, whose managers have named their teams.
  let world = newWorld()
  let league = world.game.famous[englishPremier]
  let clubs = toSeq(world.game.clubs.ids).filterIt(world.game.clubs[it].division == some(league))
  result = Contest(game: move(world.game), stage: Stage(), mistakes: mistakes,
                   random: Random(state: uint32(luck)))
  result.match = Match(competition: some(league), venue: clubs[0])
  for side in MatchSide:
    result.match.teams[side].club = some(clubs[ord(side)])
    result.clubOf(side).matchPhase = beforeMatch
    doAssert result.nameTeam(side, play)
  result.fillGround
  for side in MatchSide: result.prepare(side)

proc playToEnd*(contest: var Contest) =
  ## Play it to the end.
  contest.playMatch
  contest.rateEverybody(isFinal = true)
