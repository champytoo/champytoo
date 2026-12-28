## How the port writes down the season of a player, against the original's way.

import std/[options, os, random]
import host/[computer, live_game, processor]
import original_saves/[addresses, original_memory]
import sim/[careers, games, lists, transfers]
import world/[saved_games, worlds]
import pairs, states, suites

const
  loadHistory = 0x3C65C'u32
  noteSeason = 0x659AC'u32
  careerAt = 0x19DB78'u32.listed
  careerSize = 720
  seasonSize = 24
  thisYear = 97'u8
  playerStep = 13
  seasonState = seasonFolder / "1998-02"

proc makeUpSeason(memory: OriginalMemory; random: var Rand; number: int; club: ClubId) =
  ## Let one of the latest seasons in memory be one of this year, for a club.
  let start = careerAt + uint32(number * seasonSize)
  memory.write(start, thisYear)
  memory.write(start + 1, int16(club))
  let isArrival = random.rand(1)
  memory.write(start + 3, uint8(isArrival))
  memory.write(start + 4, uint8(isArrival * random.rand(ord(high(TransferKind)))))
  for offset in [15'u32, 16, 17, 18, 20, 21, 22, 23]:
    memory.write(start + offset, uint8(random.rand(3)))

proc putOnLoan(memory: OriginalMemory; id: PlayerId; club: ClubId) =
  var player = memory.readPlayer(id)
  player.isOnLoan = true
  player.loanClub = some(club)
  memory.writePlayer(id, player)

proc noteSeasons(computer: Computer): seq[Note] =
  ## Every so many players, some of them on loan, some with other clubs this year, and some who have
  ## just come.
  let memory = computer.memory
  let game = memory.readGame
  var random = initRand(3)
  result = @[]
  for id, player in game.players:
    if int(id) mod playerStep != 0: continue
    computer.call(loadHistory, {eax: memory.readSlot, edx: int(id)})
    let clubs = [player.club.get, ClubId(600), ClubId(601)]
    let isLent = player.isOnLoan or random.rand(2) == 0
    if isLent: memory.putOnLoan(id, random.sample(clubs[1 .. 2]))
    for number in 0 ..< random.rand(3): memory.makeUpSeason(random, number, random.sample(clubs))
    let isArrival = if isLent: 0 else: random.rand(1) # who comes on loan comes for nothing
    let fee = cast[array[2, int32]](float(isArrival * random.rand(1_000_000)))
    computer.call(noteSeason, {eax: int(id), edx: isArrival,
                               ebx: isArrival * random.rand(ord(high(TransferKind)))},
                  int(fee[0]), int(fee[1]), isArrival * random.rand(1), isArrival * random.rand(1))
    result.add Note(what: "the season of player " & $id,
                    result: memory.readBytes(careerAt, careerSize))

suite "careers":
  test "keep all seasons, however many they are, and in a saved game too":
    const years = 1998 .. 2060
    var player = Player(club: some(ClubId(0)))
    var career: Career
    for year in years:
      player.domesticSeason.games = year mod 40
      career.noteSeason(player, year)
    check career.len == years.len
    check (career[0].year, career[^1].year) == (years.b, years.a)
    let world = World(playerAnnals: List[PlayerId, PlayerAnnals](items: @[PlayerAnnals(career: career)]))
    check readSavedGame(world.toSavedGame("long")).playerAnnals[PlayerId(0)].career == career

  test "get this season as in the original":
    for state in [mainMenu.makePath, seasonState]:
      if not fileExists(state): continue
      let pair = newPair(state)
      pair.doBoth(noteSeasons)
      pair.compareEverything
