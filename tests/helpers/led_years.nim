## Persons who lead teams in a world, day after day, beside the same in the original alone.

import std/[options, os, sequtils, sets, strformat, strutils, tables]
import display_logs, match_days, original_alone, pairs, person_recordings, person_walks, states,
       visits, walks, watched_days, world_days
import ../host/[addresses, computer, devices, live_game, original_year, page_display, processor,
                slots]
import io/[comments_file, game_files]
import original_saves/original_memory
import play/whole_game
import play/days/football_year
import sim/[bugs, games, random, teams]
import sim/matches/[contests, matches]
import ui/names
import world/[bookkeeping, game_store]
import world/worlds except Player
from ui/menus import SlotNumber
from player import gameFolder

# --- Deeds ---
# What the persons in a world have really done, read from the game itself: clicks alone do not tell
# whether anything came of them.

type
  Deed* = enum
    ## What came of it, for a team that a person leads.
    bought, sold, borrowed, lent, exchangedToBuy, exchangedToSell, tookForNothing, lostForNothing
    loanToUsEnded, loanFromUsEnded, contractRenewed, friendlyArranged, friendlyCalledOff
    teamTaken, teamLeft, holidayBegun, holidayEnded, dayAway
    rivalBid ## for each day on which several persons want the same player
  Deeds* = array[Deed, int] ## how often
  Contracts = object
    ## Of a player.
    club: Option[ClubId]
    loanClub: Option[ClubId]
    ends: Option[Date]
  Moment* = object
    ## What of a world the next one is compared with.
    led: HashSet[ClubId]
    away: HashSet[ManagerId]
    contracts: seq[Contracts]
    transfers: HashSet[string]
    friendlies: HashSet[string]

func listLed(game: Game): HashSet[ClubId] =
  result = initHashSet[ClubId]()
  for id in game.clubs.ids:
    if game.findHuman(id).isSome: result.incl id

func listFriendlies(world: World; teams: HashSet[ClubId]): HashSet[string] =
  ## Those that are still to come.
  result = initHashSet[string]()
  var date = world.game.today.get
  for _ in 0 ..< 120:
    for team in teams:
      for fixture in world.calendar.fixturesOn(date, some(team)):
        if fixture.competition in world.game.friendlies: result.incl $(date, fixture.teams)
    date = date.dayAfter

func describe(transfer: Transfer): string =
  $(transfer.date, transfer.player, transfer.oldClub, transfer.newClub, transfer.kind)

proc look*(world: World): Moment =
  template game: untyped = world.game
  result = Moment(led: game.listLed)
  for human in game.humans.items:
    if human.isOnHoliday: result.away.incl human.manager
  for player in game.players.items:
    result.contracts.add Contracts(club: player.club, ends: player.contractEnds,
      loanClub: if player.isOnLoan: player.loanClub else: none(ClubId))
  for transfer in world.transfers: result.transfers.incl transfer.describe
  result.friendlies = world.listFriendlies(result.led)

proc noteTransfers(deeds: var Deeds; world: World; before: Moment) =
  for transfer in world.transfers:
    if transfer.describe in before.transfers: continue
    let (isBuyer, isSeller) = (transfer.newClub in before.led, transfer.oldClub in before.led)
    let isFree = transfer.kind in {withoutFee, contractEnding, asPlayerManager}
    if isBuyer: inc deeds[if transfer.kind == onLoan: borrowed elif isFree: tookForNothing
                          else: bought]
    if isSeller: inc deeds[if transfer.kind == onLoan: lent elif isFree: lostForNothing else: sold]
    if transfer.exchanges > 0 and isBuyer: inc deeds[exchangedToBuy]
    if transfer.exchanges > 0 and isSeller: inc deeds[exchangedToSell]

proc noteContracts(deeds: var Deeds; before, now: Moment) =
  for id, old in before.contracts:
    if id > now.contracts.high or old.club.isNone: continue
    let new = now.contracts[id]
    if old.loanClub.isSome and new.loanClub.isNone:
      if old.loanClub.get in before.led: inc deeds[loanToUsEnded]
      if old.club.get in before.led: inc deeds[loanFromUsEnded]
    if old.club == new.club and old.club.get in before.led and old.ends != new.ends and
        new.ends.isSome: inc deeds[contractRenewed]

proc note*(deeds: var Deeds; world: World; before: Moment) =
  ## Count what has happened since then.
  let now = world.look
  deeds.noteTransfers(world, before)
  deeds.noteContracts(before, now)
  deeds[teamTaken] += len(now.led - before.led)
  deeds[teamLeft] += len(before.led - now.led)
  deeds[holidayBegun] += len(now.away - before.away)
  deeds[holidayEnded] += len(before.away - now.away)

proc noteDay*(deeds: var Deeds; world: World) =
  ## Count who was on holiday on one more day, and who wants the same player as somebody else.
  for human in world.game.humans.items:
    if human.isOnHoliday: inc deeds[dayAway]
  for deal in world.deals:
    if deal.bids.countIt(world.game.isLedByHuman(it.club)) > 1: inc deeds[rivalBid]

proc noteFriendlies*(deeds: var Deeds; world: World; before: Moment) =
  ## The same for matches that were arranged or called off since then. The computer arranges some
  ## too, so this is only for the time that somebody is in the main menu.
  let now = world.listFriendlies(before.led)
  deeds[friendlyArranged] += len(now - before.friendlies)
  deeds[friendlyCalledOff] += len(before.friendlies - now)

func describe*(deeds: Deeds): string =
  ## Those that never happened too.
  result = ""
  for deed, count in deeds: result.add align($count, 5) & "  " & $deed & "\n"

# --- Led days ---
# Days of matches in a world in which persons lead teams, against those of the original alone: the
# same pages all the time, the same luck, and the same game afterwards.

type Led* = object
  ## How a day went.
  seen*: set[Sight]
  matches*: seq[Match] ## of those who lead a team, or that were watched

proc newLedDays(month: string; teams: seq[ClubId]; luck: int): WorldDays =
  newWatchedDays(seasonFolder / month, proc (memory: OriginalMemory) =
    memory.writeRandom(Random(state: uint32(luck)))
    for person, team in teams: memory.appoint(team, person))

proc playLed*(month: string; day: int; teams: seq[ClubId]; luck = 1;
             change: proc (memory: OriginalMemory) = nil): Led =
  ## Let persons lead these teams through a day of a month. `change` can do something before it.
  let days = month.newLedDays(teams, luck)
  let own = days.newMatchYear(differsWhenWatched = true)
  days.goTo(day)
  days.prepareNotes
  if change != nil: days.vary(change)
  let leader = days.newLeader(luck)
  let where = month & "-" & $day
  days.compareWalk("the matches of " & where, playMatchesAt,
                   own = proc () = own.perform(matchesArePlayed),
                   walk = proc (pages: Pair) = leader.lead(pages, where))
  days.compareStep("the tables of " & where, orderTablesAt,
                   proc () = own.perform(tablesAreOrdered))
  result.seen = leader.seen
  for fixture in days.world.calendar.fixturesOn(days.world.game.today.get):
    if fixture.report.isSome and (fixture.isToBeShown or fixture.teams.anyIt(it in teams)):
      result.matches.add days.world.readReport(fixture.report.get).match
  days.close

func has*(led: Led; kind: IncidentKind): bool =
  led.matches.anyIt(it.incidents.anyIt(it.kind == kind))

func isMatchOf*(match: Match; home, away: ClubId): bool =
  match.teams[homeSide].club == some(home) and match.teams[awaySide].club == some(away)

# --- Led years ---
# Persons who lead teams in a world, day after day and step after step, beside the same in the
# original alone. After each step they have to see the same pages, and after each day the games
# have to be the same.

type LedYear* = ref object
  days*: WorldDays
  steps*: set[DayStep] ## that have come up
  deeds*: Deeds ## of the persons
  parts: GameParts
  hosted: FootballYear
  walk: PersonWalk

const
  minuteBegins = 0x5446B'u32 ## of a match, where the original looks at the clock
  atOnce* = {dayIsPlanned, menuCloses, dayEnds} ## steps that need no page

func nameOf*(date: Date): string = &"{date.year}-{date.month:02}-{date.day:02}"

proc openStore(days: WorldDays): GameStore =
  ## Where the world is saved: in a slot of its own with the same name.
  let slot = SlotNumber(max(days.hosted.memory.readSlot, 1))
  openStore(slot, days.hosted.memory.readSlotName(slot), gameFolder)

proc openParts*(days: WorldDays): GameParts =
  ## All that ChampyToo has for a game, in the world and with the bugs of the original.
  let lines = openOfficial(gameFolder)(commentaryFile).readComments
  result = days.world.newGameParts(days.display, days.newPhotoDoors, days.openStore, lines,
                                   kept = allBugs)
  result.teamPages.ignoresShirtClicks = true
  result.menus.hasNewItems = false
  days.openPages(result.doors, result.teamPages)
  days.display.game = result.shownWorld

proc newLedYear*(days: WorldDays; next: Option[DayStep]; seed, errands: int): LedYear =
  ## Begin with this step, or with a new game. The `seed` decides on all clicks, and somebody has so
  ## many `errands` in the main menu each day at most.
  days.hosted.mendSlips
  days.hosted.standInFor(showProgressAt, proc (computer: Computer; registers: Registers): int32 =
    0)
  for computer in [days.hosted, days.screen]: computer.clock.setStep(matchStep)
  days.hosted.onReaching(minuteBegins, proc (computer: Computer) = computer.clock.turnBack)
  days.display.turnsBackClock = true
  let parts = days.openParts
  if next.isSome: parts.year.resume(next.get)
  else: parts.year.goOnAfterStart(isSavedGame = false)
  LedYear(days: days, parts: parts, walk: days.newPersonWalk(seed, errands),
          hosted: days.hosted.newOriginalYear(days.hosted.newHostDisplay))

proc prepareLed*(memory: OriginalMemory; luck: int) =
  memory.write(isMenuOpenAt, 1'u8)
  memory.lengthenDash
  memory.shareFamilyNames
  memory.writeRandom(Random(state: uint32(luck)))

proc prepareCreated*(memory: OriginalMemory) =
  ## The same for a new game, whose luck and names are the world's already. See `offerOf`.
  memory.write(isMenuOpenAt, 1'u8)
  memory.lengthenDash
  memory.shareFamilyNames
  for id, player in memory.readGame.players:
    var offered = player
    offered.transferStatus = id.offerOf(player)
    memory.writePlayer(id, offered)

proc doStep(year: LedYear; step: DayStep; where: string) =
  ## Let both do it with the same clicks.
  let (days, parts, walk) = (year.days, year.parts, year.walk)
  let (start, registers) = step.findRoutine(days.world.game.today.get)
  var answer = new int32
  walk.beginStep
  let before = days.world.look
  days.walkStep(where, proc () =
    answer[] = days.hosted.call(start, registers)
    if step == matchesArePlayed: days.sendGuestsAway,
    proc () = parts.perform(step), proc (pages: Pair) = walk.walkOn(pages, step, where))
  if step == menuOpens: year.deeds.noteFriendlies(days.world, before)
  year.deeds.note(days.world, before)
  if step == squadsAreChecked and
      ((answer[] and 0xFF) != 0) != parts.year.hasEverybodyNamedSquads:
    raise newException(Mismatch, where & ": only one lets the days go by")

proc playDay*(year: LedYear; seesSteps = false) =
  ## Do each step in both, until the next day begins. With `seesSteps` the games are compared after
  ## each of them.
  let (days, own) = (year.days, year.parts.year)
  let today = days.world.game.today.get
  days.prepareNotes
  for computer in [days.hosted, days.screen]: computer.clock.turnBack
  year.walk.beginDay(days.world.game.daysPlayed)
  while days.world.game.today.get == today:
    let step = own.nextStep.get
    let where = $step & " on " & today.nameOf
    days.hosted.memory.write(waitsForPlayerAt, uint8(days.world.plan.waitsForPlayer))
    days.hosted.memory.withClearSpareRecord(isWanted = step == seasonEnds):
      if step notin atOnce: year.doStep(step, where)
    year.steps.incl step
    if seesSteps: days.compareWorlds(where)
    own.goOn(step)
  year.deeds.noteDay(days.world)
  year.hosted.turnPage(today)
  days.screen.memory.beginDay(today.dayAfter) # which its pages tell
  days.compareWorlds("the end of " & today.nameOf)

proc today*(year: LedYear): Date = year.days.world.game.today.get

proc awaitPeople*(year: LedYear; count: int) = year.walk.people = count
  ## Let so many join before the days go by.

proc slotName*(year: LedYear): string = year.days.hosted.memory.readSlotName(SlotNumber(1))

proc tried*(year: LedYear): var CountTable[string] = year.walk.tried
  ## How often each button was clicked.

proc wish*(year: LedYear; errands: seq[Errand]) = year.walk.wishes = errands
  ## Let the persons have only these errands.

proc planHoliday*(year: LedYear; start, days: int) =
  ## Let all persons be away for so many days, after `start` more days.
  let first = year.days.world.game.daysPlayed + start
  year.walk.holiday = first ..< first + days

func trail*(year: LedYear): seq[string] = year.walk.trail
  ## What was done in the last step.

proc record*(year: LedYear) = year.days.display.log = DisplayLog()
  ## Write down all that is done from now on.

proc close*(year: LedYear) = year.days.close

# --- Person story ---
# Which teams persons are given in a world, and what becomes of them: their matches, their
# divisions and their jobs. It shows whether something that is to be compared really came up.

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
