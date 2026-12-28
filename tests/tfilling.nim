## Players who are made up for teams that have too few, against the original's.

import std/[os, random, strutils]
import host/[computer, processor]
import host/new_players_bridge
import original_saves/[addresses, game_reader, match_reader, original_memory]
import sim/[games, named_values, teams]
import sim/matches/matches
import match_maker, pairs, states, suites

const
  emptyAt = 0x669CC'u32 ## takes the made-up players out of a team again
  clubsAt = 0x585260'u32.listed
  clubSize = 0x5BA
  playersAt = 0x1F3DE0'u32.listed
  playerSize = 0x168
  randomAt = 0xF6ED8'u32.listed
  sizeAt = 0x120
  (clubAt, bannedAt) = (0x0F'u32, 0x8D'u32) ## in a player's record, as the next ones
  (loanClubAt, isOnLoanAt) = (0xBF'u32, 0xC2'u32)
  (injuredAt, suspendedAt) = (0xCB'u32, 0xD2'u32)
  competitionCount = 50'u32
  mostNew = 34
  clubStep = 7
  someMonth = stateFolder / "season" / "1998-03"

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
  computer.call(emptyAt, {eax: int(club)})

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
