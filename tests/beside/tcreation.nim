## How a new game is made, and what its players are like, against the original's way.

import std/[options, os, random, strutils]
import helpers/[differences, lone_days, match_days, new_worlds, original_alone, pairs, states,
                suites]
import host/[addresses, computer, live_game, player_bridges, processor, slots]
import original_saves/[fixture_reader, game_reader, original_memory]
import sim/[games, lists, teams]
import sim/matches/matches
import sim/players/injuries
from helpers/player import close, computer

# --- A whole game ---
# A new game as ChampyToo creates it from the official files, against one that the original has
# created by itself.

const newGames = [
  NewGame(leagues: {england, italy, spain}, luck: usualLuck),
  NewGame(leagues: {scotland, germany, france}, luck: usualLuck),
  NewGame(leagues: {netherlands, belgium, portugal}, luck: usualLuck),
  NewGame(leagues: {england, germany}, luck: usualLuck, keepsSome: true),
  # Here somebody without a club becomes as good as an injured player was.
  NewGame(leagues: {england, germany, italy}, luck: usualLuck, keepsSome: true)]

proc findDifference(game: NewGame): string =
  ## What is not the same in the two, or "".
  let own = game.create
  let player = restoreFrom(game.makePath, originalOnly)
  player.computer.memory.forgetUnread(own)
  let hosted = player.computer.readWorld
  player.close
  hosted.plan = own.plan # What comes next is only decided after this.
  hosted.shareNameOrder(own)
  for world in [hosted, own]: world.putInOrder
  findDifference(hosted, own)

suite "the creation of a game":
  for game in newGames:
    test "is the original's with " & $game.leagues: check findDifference(game) == ""

# --- How players begin ---
# How players come into the game and get hurt by ChampyToo's rules, against the original's.

const
  chance = -1
  patientTimes = 30 ## for what happens to one of them now and then
  injuryTimes = 6

proc newBeginningPair(path: string): Pair =
  result = newPair(path)
  result.setForgotten

proc noteEffect(computer: Computer; id: PlayerId; what: string): Note =
  let start = playersAt + uint32(int(id) * playerSize)
  Note(what: what & " of player " & $id,
       result: computer.memory.readBytes(start, playerSize) &
         computer.memory.readBytes(randomAt, 4))

proc vary(game: Game; player: var Player; random: var Rand) =
  ## Let him be somebody whom the rules treat in another way.
  if random.rand(2) == 0: player.reputation = 0
  if random.rand(1) == 0: player.isInjuryKnown = false
  if random.rand(1) == 0: player.attributes[injuryProneness] = random.rand(1 .. 80)
  if random.rand(2) == 0: player.born.year = random.rand(1955 .. 1981)
  if random.rand(3) == 0: player.caps = random.rand(30)
  if random.rand(3) == 0: player.weakSpot = noInjury.after(random.rand(1 .. ord(high(Injury))))
  if random.rand(9) == 0:
    player.club = random.sample([game.freeTransfer, game.schoolboy, game.retired, game.nonLeague])

proc beginAll(computer: Computer): seq[Note] =
  let memory = computer.memory
  let game = memory.readGame
  var random = initRand(7)
  result = @[]
  for id in game.players.ids:
    var player = memory.readPlayer(id)
    let isPatient = player.secondName in ["Shearer", "Parkinson", "Anderton", "Grant", "Dicks"]
    if int(id) mod 4 != 0 and not isPatient: continue
    if isPatient: player.isInjuryKnown = false else: game.vary(player, random)
    memory.writePlayer(id, player)
    for time in 1 .. (if isPatient: patientTimes else: 1):
      if isPatient: memory.writePlayer(id, player)
      computer.call(beginAt, {eax: int(id), edx: random.rand(1)})
      result.add computer.noteEffect(id, "the beginning")

proc injureAnybody(computer: Computer; id: PlayerId; random: var Rand) =
  ## By chance, or with a certain injury.
  let injury = if random.rand(3) == 0: random.rand(1 .. ord(high(Injury))) else: chance
  computer.call(injureAt, {eax: int(id), edx: random.rand(1), ebx: injury, ecx: random.rand(1)})

proc injureForLong(computer: Computer; id: PlayerId; random: var Rand) =
  ## For a certain time, after which many never recover.
  computer.call(injureAt, {eax: int(id), edx: random.rand(200 .. 250),
                         ebx: random.rand(1 .. ord(high(Injury))), ecx: random.rand(100 .. 250)})

proc injureMany(computer: Computer): seq[Note] =
  let memory = computer.memory
  let game = memory.readGame
  var random = initRand(8)
  result = @[]
  for id in game.players.ids:
    var player = memory.readPlayer(id)
    game.vary(player, random)
    # Few can become as good as somebody like this, so that the search for one takes long.
    if random.rand(2) == 0:
      player.ability = random.rand(150 .. 185)
      player.potential = 190
    memory.writePlayer(id, player)
    computer.injureAnybody(id, random)
    result.add computer.noteEffect(id, "an injury")
    for time in 1 .. injuryTimes:
      computer.injureForLong(id, random)
      result.add computer.noteEffect(id, "a long injury")

suite "how players come into the game":
  test "is the original's on the first day":
    let pair = newBeginningPair(mainMenu.makePath)
    pair.doBoth(beginAll)
    pair.compareEverything
  test "is the original's in the middle of a season":
    if fileExists(seasonState):
      let pair = newBeginningPair(seasonState)
      pair.doBoth(beginAll)
      pair.compareEverything

suite "how players get hurt":
  test "is the original's for any injury":
    for path in [matchDay.makePath, seasonState]:
      if not fileExists(path): continue
      let pair = newPair(path)
      pair.doBoth(injureMany)
      pair.compareEverything

# --- What is not known of a player ---
# How ChampyToo makes up what is not known of a player, against the original's way.

const
  attributesAt = 0xEA'u32 ## in a player's record
  attributeCount = 24
  summerState = seasonFolder / "1998-06"

proc forget(memory: OriginalMemory; start: Address; random: var Rand) =
  ## Leave a player with less than everything known.
  proc blank(offset, size: int) =
    for i in 0 ..< size: memory.write(start + uint32(offset + i), 0'u8)
  for (offset, size) in [(0x14, 1), (0x15, 1), (0x16, 1), (0x17, 2), (0x18, 2), (0x1A, 2),
                         (0x1C, 2)]:
    if random.rand(2) == 0: blank(offset, size)
  if random.rand(3) == 0: # somebody who can play in some places, but has none of his own
    for offset in [0x17'u32, 0x18, 0x19]:
      memory.write(start + offset, uint8(random.rand(255)) and 0x55)
  if random.rand(9) == 0: memory.write(start + 0x1C, -1'i16)
  let mostUnknown = random.rand(attributeCount)
  for i in 0 ..< attributeCount:
    if random.rand(attributeCount) < mostUnknown: blank(int(attributesAt) + i, 1)
    elif random.rand(3) == 0:
      memory.write(start + attributesAt + uint32(i), uint8(random.rand(1 .. 7)))

proc completeAll(computer: Computer; isNewGame: bool; step: int): seq[Note] =
  let memory = computer.memory
  var random = initRand(5)
  memory.write(settingUpAt, uint8(isNewGame))
  result = @[]
  for number in countup(0, memory.countPlayers - 1, step):
    let start = playersAt + uint32(number * playerSize)
    if random.rand(4) > 0: memory.forget(start, random)
    let before = memory.readBytes(start, playerSize)
    computer.call(completeAt, {eax: number, edx: 0})
    result.add Note(what: "player " & $number & " " & before.toHex,
                    result: memory.readBytes(start, playerSize) & memory.readBytes(randomAt, 4))

proc completeAtStart(computer: Computer): seq[Note] = computer.completeAll(true, 3)
proc completeLater(computer: Computer): seq[Note] = computer.completeAll(false, 3)

suite "what is not known of a player":
  test "is made up as in the original when a game begins":
    let pair = newPair(mainMenu)
    pair.setForgotten
    pair.doBoth(completeAtStart)
    pair.compareEverything
  test "is made up as in the original for those who come later":
    let pair = newPair(if fileExists(summerState): summerState else: mainMenu.makePath)
    pair.setForgotten
    pair.doBoth(completeLater)
    pair.compareEverything

# --- New players ---
# New players who are not in the database, against the original's.

const
  listAt = spareMemory
  countAt = listAt + 0x10000 ## behind the list, which is shorter
  countryStep = 3

proc listNames(computer: Computer): seq[Note] =
  ## The names of both kinds that every third country has for new players.
  let memory = computer.memory
  result = @[]
  for id, country in memory.readGame.clubs:
    if country.continent.isNone or int(id) mod countryStep != 0: continue
    for kind in 1 .. 2:
      let start = int(id) - 100 # it can be negative
      computer.call(listNamesAt, {eax: start, edx: int(id), ebx: kind, ecx: int(listAt)},
                    int(countAt))
      let count = int(memory.read(countAt, uint32))
      result.add Note(what: "names of kind $1 from $2".format(kind, id),
                      result: memory.readBytes(listAt, 4 * count))

suite "new players":
  test "have names of their country":
    let pair = newPair(mainMenu)
    pair.doBoth(listNames)
    pair.compareEverything

# --- Teams with too few players ---
# Players who are made up for teams that have too few, against the original's.

const
  sizeAt = 0x120 ## of its squad, in a club's record
  (clubAt, bannedAt) = (0x0F'u32, 0x8D'u32) ## in a player's record, as the next ones
  (loanClubAt, isOnLoanAt) = (0xBF'u32, 0xC2'u32)
  (injuredAt, suspendedAt) = (0xCB'u32, 0xD2'u32)
  competitionCount = 50'u32
  mostNew = 34
  clubStep = 7
  someMonth = seasonFolder / "1998-03"

proc makeUnavailable(memory: OriginalMemory; random: var Rand; game: Game; id: ClubId;
                     side: MatchSide) =
  ## Give some of a squad a reason not to play: an injury, a suspension, or that the other team of
  ## the match has lent him.
  let club = game.clubs[id]
  let lender = memory.readMatch.teams[if side == homeSide: awaySide else: homeSide].club.get
  for i in 0 ..< club.squadSize:
    let start = playersAt + Address(int(club.squad[i].get) * playerSize)
    case random.rand(9)
    of 0: memory.write(start + injuredAt, int16(random.rand(1 .. 9)))
    of 1, 2:
      for kind in 0'u32 .. 2: # of competitions, and until further notice
        memory.write(start + suspendedAt + 9 * kind, uint16(1))
    of 3:
      for competition in 0'u32 ..< competitionCount:
        memory.write(start + bannedAt + competition, uint8(random.rand(4)))
    of 4:
      memory.write(start + isOnLoanAt, 1'u8)
      memory.write(start + loanClubAt, int16(id))
      memory.write(start + clubAt, int16(lender))
    else: discard

proc fillUp(computer: Computer; game: Game; club: ClubId; isForMatch: bool): Note =
  ## Fill up one team, and see who is in it and who is new.
  let memory = computer.memory
  computer.call(fillUpAt, {eax: int(club), edx: ord(isForMatch)})
  let newPlayers = playersAt + Address(game.players.len * playerSize)
  result = Note(what: "club $1 with $2, for a match $3".format(club, game.clubs[club].squadSize,
                                                              isForMatch),
                result: memory.readBytes(clubsAt + Address(int(club) * clubSize), clubSize) &
                  memory.readBytes(newPlayers, mostNew * playerSize) &
                  memory.readBytes(randomAt, 4))
  computer.call(sendAwayAt, {eax: int(club)})

proc fillAll(computer: Computer): seq[Note] =
  ## Fill up every few teams, some after most of their players have left.
  let memory = computer.memory
  let game = memory.readGame
  var random = initRand(1)
  result = @[]
  for id, club in game.clubs:
    if int(id) mod clubStep != 0 or not game.isReal(id): continue
    if int(id) mod 2 == 0:
      memory.write(clubsAt + Address(int(id) * clubSize + sizeAt),
                   uint8(random.rand(0 .. club.squadSize)))
    for isForMatch in [false, true]:
      if isForMatch:
        memory.makeUpMatch(random)
        let side = homeSide.after(random.rand(1))
        memory.setTeam(side, id, beforeMatch)
        memory.makeUnavailable(random, game, id, side)
      result.add computer.fillUp(game, id, isForMatch)

proc compareFillings(pair: Pair) =
  pair.doBoth(fillAll)
  pair.compareEverything

suite "teams with too few players":
  test "get those that the original makes up":
    newPair(matchDay).compareFillings

  test "get the same later in a season":
    if fileExists(someMonth): newPair(someMonth).compareFillings
    else: skip()
