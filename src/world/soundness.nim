## Whether a world that comes from elsewhere hangs together: each club, person or competition that
## something points to has to be there, and so has each place in a list.

import std/[math, options]
import worlds

const
  latestYear = 2200
  mostMoney = 1e15 ## far more than anybody can have
  mostOfAnything = 1_000_000_000_000 ## Sums of larger numbers could be too large for the program.
  mostLetters = 1000 ## in a name or another text

func inspect(id: AnyId; count: int): string =
  if int(id) notin 0 ..< count: ": there is no " & $typeof(id) & " " & $id else: ""

func inspect(date: Date): string =
  ## Of some only the month is known, or nothing at all.
  if date.month notin 0 .. 12 or date.day notin 0 .. 31 or date.year > latestYear:
    ": there is no day like " & $date
  else: ""

func inspect(money: float): string =
  if money.classify in {fcNan, fcInf, fcNegInf} or abs(money) > mostMoney:
    ": it cannot be " & $money
  else: ""

func inspect(number: SomeInteger): string =
  if int(number) notin -mostOfAnything .. mostOfAnything: ": it cannot be " & $number else: ""

func inspect(text: string): string =
  if text.len > mostLetters: ": it has " & $text.len & " letters" else: ""

func inspectFormer(player: Option[PlayerId]): string =
  ## A player who was made up for a match may be long gone, and then his number leads nowhere.
  if player.isSome and int(player.get) < 0: ": there is no PlayerId " & $player.get else: ""

func inspectSelf(club: Club): string =
  ## What is wrong with the numbers of a club that say where something is.
  if club.squadSize notin 0 .. mostSquadPlayers: return ".squadSize: it is " & $club.squadSize
  for place in 0 ..< club.squadSize:
    if club.squad[place].isNone: return ".squad: nobody is at " & $place
  for shirt in [club.captain, club.corners, club.penalties, club.freeKicks]:
    if shirt notin 0 .. shirtCount: return ": there is no shirt " & $shirt
  for shirt in club.nextPenalties:
    if shirt notin -1 .. shirtCount: return ".nextPenalties: there is no shirt " & $shirt
  ""

func inspectSelf(competition: Competition): string =
  ## Before the first round and after the last one it is in none.
  if competition.currentRound notin -1 .. competition.rounds.len:
    ".currentRound: it is " & $competition.currentRound
  else: ""

func inspectSelf(line: Standing): string =
  if line.played notin line.positions.low .. line.positions.high:
    ".played: it is " & $line.played
  else: ""

func inspect(fixture: Fixture; world: World): string =
  if int(fixture.competition) in 0 ..< world.game.competitions.len and
      fixture.round notin 0 .. world.game.competitions[fixture.competition].rounds.high:
    return ".round: there is no round " & $fixture.round
  if fixture.report.isSome and fixture.report.get notin 1 .. world.reports.len:
    ".report: there is no report " & $fixture.report.get
  else: ""

func findFault[T](thing: T; world: World): string =
  ## What is wrong with something in a world, and where in it. Empty if nothing is.
  # Which of these it takes depends on the type.
  template examine(name: string; part: untyped) {.used.} =
    let fault = findFault(part, world)
    if fault != "": return name & fault
  template require(fault: string) {.used.} =
    if fault != "": return fault
  result = ""
  when T is ClubId: result = thing.inspect(world.game.clubs.len)
  elif T is PlayerId: result = thing.inspect(world.game.players.len)
  elif T is ManagerId: result = thing.inspect(world.game.managers.len)
  elif T is HumanId: result = thing.inspect(world.game.humans.len)
  elif T is CompetitionId: result = thing.inspect(world.game.competitions.len)
  elif T is Date | float | string: result = thing.inspect
  elif T is SomeInteger and T isnot bool: result = thing.inspect
  elif T is Guest: examine(".player", thing.player) # his number is behind those of all others
  elif T is Option:
    if thing.isSome: examine("", thing.get)
  elif T is List: examine("", thing.items)
  elif T is NameBook: examine(".names", thing.names) # it finds them by numbers of its own
  elif T is Stored: examine("", thing.value)
  elif T is StoredRow:
    for place in 0 ..< thing.len: examine("[" & $place & "]", thing[place])
  elif T is seq | array:
    for place in low(thing) .. high(thing): examine("[" & $place & "]", thing[place])
  elif T is object | tuple:
    when T is Club | Competition | Standing: require(thing.inspectSelf)
    when T is Fixture: require(thing.inspect(world))
    for name, part in fieldPairs(thing):
      when T is Club and name == "squad":
        # Behind its members are the numbers of some who left, and of players made up for a match.
        examine("." & name, part[0 ..< thing.squadSize])
      elif T is Appearance | ReportedName and part is Option[PlayerId]: require(part.inspectFormer)
      else: examine("." & name, part)

func findFault*(world: World): string =
  ## What is wrong with a world, and where in it. Empty if nothing is.
  if world.game.today.isNone: return ".game.today: it is missing"
  for name, part in fieldPairs(world[]):
    let fault = findFault(part, world)
    if fault != "": return "." & name & fault
  ""
