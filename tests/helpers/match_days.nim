## What tests need that let the original play the matches of real days, or of made-up ones.

import std/[options, random]
import pairs, player, states
import ../host/[addresses, computer, devices, live_competitions, live_game, processor]
import original_saves/original_memory
import sim/[calendar, lists]
import sim/competitions/rounds
import sim/matches/[matches, pitch]
import sim/games except Player

# --- Match days ---
# What tests need that let the original play the matches of real days.

const
  timesOfDay* = @[(0x46C'u32.toListed, 4), (0xA06060'u32, 4)]
    ## Times that a computer notes. The original looks at the clock in every match, ChampyToo only
    ## if somebody watches.

  timeRead = 0x1E3C2'u32 ## the end of a routine that tells the time of day
  sameTime = 40000'u32
  dashesAt = 0xEC5C4'u32.listed
  firstMatchDay* = Date(day: 9, month: 8, year: 1997)
  dayIndexAt = 0x1F3AA0'u32
  fixturesAt = 0x97F6A4'u32
  daySize = 0x695
  countAt = 0x693
  fixtureSize = 0xE
  notPlayed = 3
  watchedAt = 0xA
  isWatched = 0x10'u8
  rulesAt = 0x173382'u32.listed ## for a draw, of each round of each competition
  roundSize = 7'u32
  competitionSize = 0x7D4'u32

  # The original reads some of its notes before it has written them. They are given what ChampyToo
  # takes, at places in the stack that count from a register.
  courseBegun = 0x54240'u32
  startNote = 0x66 ## the zone that the ball comes from
  keeperNote = 0x46 ## whether the last opponent was the goalkeeper
  shotBegun = 0x56A12'u32
  blockNote = 8 ## how good the man in the way of a shot is, if there is one
  changeBegun = 0x6FFCD'u32
  placesNote = 0x390 ## the new places of the squad, also of those who have none
  runsNote = 0x370
  levelsBegun = 0x72ABC'u32
  leaderNote = 8 ## how much the best leader steadies the others, before the first one is known
  wearerFound = 0x72B0C'u32 ## in a loop over the shirts, whose end is the next one
  nextShirt = 0x72E00'u32
  nobody = 0xFFFF'u32

  # The distances from behind the goal, for which there is no list: the original takes what is after
  # the others, which are the deals about players. It looks them up at two places.
  zoneCount = 25
  lostRow = 25
  distanceForPass = 0x54B79'u32
  passKnown = 0x54B80'u32
  distanceForTackle = 0x565AB'u32
  tackleKnown = 0x565B2'u32

  # A match that is played while another one is shown.
  asideBegun = 0x5362E'u32
  asideOver = 0x53633'u32

  clubsAt = 0x585260'u32
  shirtsAt = 0x121
  squadAt = 0xDA
  squadSizeAt = 0x120
  matchShirtsAt = 0x1F3F43'u32

proc noteStart(computer: Computer) =
  ## A match begins as if the ball came from the center spot.
  let notes = computer.processor[ebp]
  computer.memory.write(notes + startNote, uint8(centerSpot))
  computer.memory.write(notes + keeperNote, 0'u8)

proc noteBlock(computer: Computer) =
  ## At a penalty nobody is in the way, but the original draws a number for how good he is.
  computer.memory.write(computer.processor[esp] + blockNote, 0'i32)

proc noteLeader(computer: Computer) =
  computer.memory.write(computer.processor[esp] + leaderNote, 0'u8)

proc skipNobody(computer: Computer) =
  ## Where nobody wears a shirt, as when a country has too few players, the original takes the bytes
  ## before its list of players for one, and draws how well he can play. Nothing uses the
  ## result, whatever it is, but the random numbers after it are others: ChampyToo leaves it out.
  if (computer.processor[esi] and nobody) != nobody: return
  computer.processor[ebx] = computer.processor[ebx] + 1 # the number of the shirt
  computer.processor[eip] = nextShirt.listed

proc notePlaces(computer: Computer) =
  ## Whoever goes off keeps his place. It matters if he still has the ball.
  let memory = computer.memory
  let club = (clubsAt + (computer.processor[eax] and 0xFFFF) * clubSize).listed
  for i in 0'u32 ..< uint32(memory.read(club + squadSizeAt, uint8)):
    let id = memory.read(club + squadAt + 2 * i, uint16)
    let shirt = memory.read((matchShirtsAt + uint32(id) * playerSize).listed, uint8)
    let place = club + shirtsAt + 4 * uint32(shirt)
    if shirt == 0: continue
    memory.write(computer.processor[esp] + placesNote + i, memory.read(place + 2, uint8))
    memory.write(computer.processor[esp] + runsNote + i, memory.read(place + 3, uint8))

proc stopTime*(player: Player) =
  ## New names restart the random numbers by the time of day: let it be always the same.
  player.computer.onReaching(timeRead, proc (computer: Computer) =
    computer.processor[eax] = sameTime)

func lostDistance(row, column: int): Option[int16] =
  ## What ChampyToo takes, if it is one of these distances.
  if row == lostRow and column in 9 .. 16: some(int16(distance(Zone(23), Zone(column))))
  else: none(int16)

proc notePassDistance(computer: Computer) =
  ## `ebx` has the row and `edx` the column. The number comes into the upper half of `edx`.
  let found = lostDistance(int(computer.processor[ebx]) div (2 * zoneCount),
                           int(computer.processor[edx]))
  if found.isNone: return
  computer.processor[edx] = uint32(found.get) shl 16
  computer.processor[eip] = passKnown.listed

proc noteTackleDistance(computer: Computer) =
  ## `eax` has both, and the number comes into the lower half of `edi`.
  let place = int(computer.processor[eax]) div 2
  let found = lostDistance(place div zoneCount, place mod zoneCount)
  if found.isNone: return
  computer.processor[edi] = (computer.processor[edi] and 0xFFFF0000'u32) or uint32(found.get)
  computer.processor[eip] = tackleKnown.listed

proc holdClockAside(computer: Computer) =
  ## The original looks at the clock in every match, and ChampyToo only in those that are shown. So
  ## no time is to pass in a match that is played while another one is shown.
  var time: Option[string]
  computer.onReaching(asideBegun, proc (computer: Computer) = time = some($computer.clock))
  computer.onReaching(asideOver, proc (computer: Computer) =
    if time.isNone: return # there was no match left to play
    computer.clock.continueFrom(time.get)
    time.reset)

proc clearUnknowns*(pair: Pair) =
  ## Where the original reads what it does not know, let it know what ChampyToo takes. The matches
  ## in both computers are played by the original itself.
  for player in pair.players:
    let computer = player.computer
    player.stopTime
    computer.onReaching(courseBegun, noteStart)
    computer.onReaching(shotBegun, noteBlock)
    computer.onReaching(changeBegun, notePlaces)
    computer.onReaching(levelsBegun, noteLeader)
    computer.onReaching(wearerFound, skipNobody)
    computer.onReaching(distanceForPass, notePassDistance)
    computer.onReaching(distanceForTackle, noteTackleDistance)
    computer.holdClockAside

func findDay*(memory: OriginalMemory; day: int): Address =
  ## Where the matches of a day of this month are, or 0 if there are none.
  let month = int(memory.read(todaysMonthAt, uint8))
  let index = memory.read((dayIndexAt + uint32(day * 0x1A + 2 * month)).listed, int16)
  if index < 0: 0'u32 else: (fixturesAt + uint32(int(index) * daySize)).listed

iterator matchesOf*(memory: OriginalMemory; day: int): int =
  ## The numbers of the matches of a day that were not played yet.
  let start = memory.findDay(day)
  if start != 0:
    for i in 0 ..< int(memory.read(start + countAt, int16)):
      if (memory.read(start + uint32(i * fixtureSize + 13), uint8) and notPlayed) == 0: yield i

proc lengthenDash*(memory: OriginalMemory) =
  ## Whoever loses a shirt gets a shorter dash in its place than the others in the original's list
  ## of the squad. ChampyToo always writes the same.
  memory.write(dashesAt + 2, uint8('-'))

proc setWatched*(memory: OriginalMemory; day, match: int) =
  ## Let a match be shown although nobody plays in it.
  let place = memory.findDay(day) + uint32(match * fixtureSize) + watchedAt
  memory.write(place, memory.read(place, uint8) or isWatched)

proc setRule*(memory: OriginalMemory; competition: CompetitionId; round: int; rule: AfterDraw) =
  ## Let a draw in this round be decided in this way.
  let rounds = rulesAt + uint32(competition) * competitionSize
  memory.write(rounds + uint32(round) * roundSize, uint8(rule))

proc setRule*(memory: OriginalMemory; day, match: int; rule: AfterDraw) =
  ## The same for the round of a match.
  let fixture = memory.findDay(day) + uint32(match * fixtureSize)
  let competition = memory.read(fixture, uint8) and 0x7F
  let round = memory.read(fixture + 1, uint8) and 0x7F
  memory.setRule(CompetitionId(competition), int(round), rule)

proc watchToEnd*(pair: Pair; where: string) =
  ## Go on with a match that a page is open of, leave every page at once, and say yes to all.
  const (mostSteps, question) = (300, [0, yesControl])
  var (hasEnded, step) = (false, 0)
  while not hasEnded:
    inc step
    if step > mostSteps: raise newException(Mismatch, where & " does not end")
    let now = where & ", step " & $step
    hasEnded = if pair.original.has(doneControl): pair.press(doneControl, now).isSome
               elif pair.original.controlNumbers == question: pair.press(yesControl, now).isSome
               else: pair.act(now, proc (player: Player) = player.wait).isSome

# --- Match maker ---
# Matches made up for a test: some way in, with whatever may have happened.

const
  minuteAt = 0xA41EBC'u32.listed
  levelsAt = 0x10E972'u32.listed
  levelSize = 0xF5
  lineupSize = 11
  phaseAt = clubsAt + 0x177

proc makeUpAppearance(random: var Rand; number: int): Appearance =
  let first = if number <= lineupSize: replaced else: onBench
  result.status = random.rand(first .. high(AppearanceStatus))
  if result.status == cameOn: result.minuteOn = random.rand(1 .. 90)

proc makeUpMatch*(memory: OriginalMemory; random: var Rand) =
  ## Turn the match in memory into another one between the same teams.
  var match = memory.readMatch
  memory.write(minuteAt, int16(random.rand(0 .. 100)))
  for side, team in match.teams.mpairs:
    team.importance = random.rand(0 .. 20)
    team.sentOffCount = random.rand(0 .. 2)
    team.substitutions = random.rand(0 .. 3)
    for number, appearance in team.appearances.mpairs:
      appearance = random.makeUpAppearance(number)
      memory.write(levelsAt + uint32(levelSize * (ord(side) * shirtCount + number - 1)),
                   int16(random.rand(0 .. 200)))
  memory.writeMatch(match)

proc setTeam*(memory: OriginalMemory; side: MatchSide; club: ClubId; phase: MatchPhase) =
  ## Let a club be a side of the match in memory, which it has yet to play or not.
  var match = memory.readMatch
  match.teams[side].club = some(club)
  memory.writeMatch(match)
  memory.write(phaseAt + uint32(int(club) * clubSize), uint8(ord(phase)))

proc makeAvailable*(memory: OriginalMemory) =
  ## Let every player play who would be out of today's match.
  for id, player in memory.readGame.players:
    var changed = player
    changed.isUnavailable = false
    memory.writePlayer(id, changed)
