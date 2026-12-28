## New games that the original has created all by itself, and the same ones of a world.

import std/[algorithm, options, os, sequtils]
import forgotten, lone_days, pairs, player, states, world_days
import host/[computer, live_clubs, live_facts, live_game, live_players, live_random, snapshot]
import io/official_files
import original_saves/[addresses, original_memory, sentences]
import sim/games except Player
import sim/[name_book, teams]
import ui/start_menu
import world/creation
from invented/invented_game import isInvented
import world/worlds except Player

type NewGame* = object
  ## Which one it is.
  leagues*: set[Country]
  luck*: Random ## when the original begins to load it
  keepsSome*: bool
    ## Clubs keep some players of whom nobody knows when they came. There is none in the files.

const
  usualLuck* = Random(state: 1997)
    ## The original's games with it are kept with the other states, as several tests use them.
  printOnConsole = 0xBE168'u32
  loadingBegins = 0x37238'u32
  beginGameAt = 0x46014'u32
  chooseTeamAt = 0x753A0'u32
  settingUpAt = 0xA44965'u32.listed
  gameStartedAt = 0xA44960'u32.listed ## the main loop looks at these two
  dayDoneAt = 0xA4495C'u32.listed
  today = [0xA4496C'u32.listed, 0xA4496E'u32.listed, 0xA4496F'u32.listed]
  lastSaved = [0xA44974'u32.listed, 0xA44968'u32.listed, 0xA44967'u32.listed]
  slot = 1
  (finalsAt, winnerAt, runnerUpAt) = (0x5D4'u32, 3'u32, 5'u32) ## in a competition

func nameOf(game: NewGame): string =
  result = "new"
  for country in game.leagues: result.add "-" & $country
  result.add "-" & $game.luck.state
  if game.keepsSome: result.add "-kept"

func isKept(id: PlayerId; player: games.Player): bool = player.joined.isNone and int(id) mod 5 == 0

proc keepSome(computer: Computer) =
  let memory = computer.memory
  for id, player in memory.readGame.players:
    if not id.isKept(player): continue
    var kept = player
    kept.transferStatus = keptByClub
    memory.writePlayer(id, kept)

proc endStart(memory: OriginalMemory) =
  ## What the original does when people have chosen their teams.
  for i, place in lastSaved: memory.write(place, memory.read(today[i], uint8))
  memory.write(gameStartedAt, 1'u8)
  memory.write(dayDoneAt, 0'u8)
  memory.write(settingUpAt, 0'u8)

proc make(game: NewGame): Player =
  ## Let the original create it, from its first menu on.
  result = restore(starting, originalOnly)
  result.setForgottenOfOriginal
  let computer = result.computer
  let (hasBegun, after) = (new bool, new Random)
  computer.onReaching(printOnConsole, proc (computer: Computer) = computer.returnFromRoutine)
  computer.onReaching(loadingBegins, proc (computer: Computer) =
    if not hasBegun[]: computer.memory.writeRandom(game.luck)
    hasBegun[] = true)
  if game.keepsSome: computer.onReaching(beginGameAt, keepSome)
  computer.onReaching(chooseTeamAt, proc (computer: Computer) =
    after[] = computer.memory.readRandom)
  result.press(startTargets[newGameItem])
  for number, country in leaguesInOrder:
    if country in game.leagues: result.press(number)
  for number in [doneControl, slot]: result.press(number)
  result.typeText("!")
  computer.memory.writeRandom(after[])
  computer.memory.endStart

proc makePath*(game: NewGame): string =
  ## Where the original's memory is with this game, which is created if it is missing.
  let folder = if game.luck == usualLuck: keptFolder else: newFolder()
  result = folder / game.nameOf & "-" & $snapshotVersion
  if fileExists(result): return
  let player = game.make
  player.save(result)
  player.close

proc create*(game: NewGame): World =
  ## The same game without the original, but with its mistakes.
  let wanted = NewWorld(leagues: game.leagues, random: game.luck, mistakes: allMistakes,
                        readOfficial: openOfficial(gameFolder))
  result = wanted.setUp
  for step in LoadingStep:
    if step == beginGame and game.keepsSome:
      for id, player in result.game.players.items.mpairs:
        if PlayerId(id).isKept(player): player.transferStatus = keptByClub
    result.load(wanted, step)
  result.endSetUp

proc writeLastFinal(memory: OriginalMemory; id: CompetitionId; final: PastFinal) =
  let start = id.placeOf.address + finalsAt
  memory.write(start + winnerAt, int16(final.winner.get))
  memory.write(start + runnerUpAt, int16(final.runnerUp.get))

proc shareInvented(memory: OriginalMemory; own: World) =
  ## An invented database lacks some that the original takes for granted: who won the last cups, and
  ## the player of the dearest transfer.
  for id, campaign in own.campaigns:
    if campaign.finals.len > 0 and campaign.finals[0].winner.isSome:
      memory.writeLastFinal(id, campaign.finals[0])
  if own.game.dearestTransfer.date.isNone: memory.writeDearestTransfer(FeeRecord())

proc forgetUnread*(memory: OriginalMemory; own: World) =
  ## The original leaves some things at 0 that mean something else to the port, but nobody reads
  ## them: the rounds of a competition that is not planned yet, and its host if it has none; who
  ## comes after the last one in a squad; how a club without a country plays; and the club that
  ## borrows a player who is not on loan. Let it have what the port has there.
  if gameFolder.isInvented: memory.shareInvented(own)
  let hosted = memory.readGame
  for id, competition in hosted.competitions:
    var same = competition
    if competition.rounds.allIt(it == competition.rounds[0] and it.date.isNone): same.rounds = @[]
    if competition.host == some(ClubId(0)): same.host = none(ClubId)
    memory.writeCompetition(id, same)
  for id, club in hosted.clubs:
    var same = club
    let other {.cursor.} = own.game.clubs[id]
    for place in club.squadSize .. club.squad.high: same.squad[place] = other.squad[place]
    if club.nation.isNone and not club.isNational:
      (same.formation, same.style) = (other.formation, other.style)
    memory.writeClub(id, same)
  for id, player in hosted.players:
    if player.isOnLoan or player.loanClub.isNone: continue
    var same = player
    same.loanClub = none(ClubId)
    memory.writePlayer(id, same)

proc takeNameOrder*(world: World; memory: OriginalMemory) =
  ## The original names a few competitions in another order than the rest. No name comes before
  ## those of competitions, and nobody asks which of them was first.
  let other = World(game: Game())
  memory.readNamesAlone(other)
  template shared(each: World): untyped = each.names.names
  let count = world.shared.countIt(it.holder == competitions)
  func isBefore(one, other: SharedName): int = cmp((one.text, one.owner), (other.text, other.owner))
  if other.shared.len >= count and
      world.shared[0 ..< count].sorted(isBefore) == other.shared[0 ..< count].sorted(isBefore):
    world.shared[0 ..< count] = other.shared[0 ..< count]

proc newWorldDays*(game: NewGame): WorldDays =
  ## Such a game, created by a world and beside it by the original.
  let own = game.create
  newWorldDays(game.makePath, proc (memory: OriginalMemory) =
    memory.forgetUnread(own)
    own.takeNameOrder(memory), created = own)
