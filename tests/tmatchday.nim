## A match from the naming of the teams to its report, against the original's.

import std/[options, sets, strutils]
import host/[computer, layout, live_game, live_match, processor]
import original_saves/[fixture_reader, original_memory]
import sim/[contests, fixtures, lists, obstacles, players, shirt_colors]
import ui/[display, team_sheet]
import match_days, pairs, player, states, suites, walks

const
  chooseColorsAt = 0x5A990'u32
  photoStaysAt = 0xA44981'u32
  isAwayAt = 0x67D98'u32
  cupBarAt = 0x67B28'u32
  isFilledAt = 0xA0572C'u32.listed ## a byte for each team
  england = ClubId(755)
  noControl = 0
  mostTrouble = 3
  colorStep = 7 ## of all combinations

  # While a match goes on that nobody watches, only the original moves the arrow on the last page:
  # the part of the picture that the graphics card's window shows, and what is behind the arrow.
  arrowScratch = @[(videoWindow.toListed, 0x10000), (0xADFEE5'u32, 0x81)]

type
  Footballer = players.Player
  Trouble = proc (memory: OriginalMemory; club: var Club) {.nimcall.}
    ## Something that is wrong with a team.

func findOther(memory: OriginalMemory): Fixture =
  ## The first match of that day in which nobody plays.
  for fixture in memory.readFixtures(firstMatchDay):
    if arsenal notin fixture.teams: return fixture
  raise newException(KeyError, "there is no such match")

proc nameTeam(memory: OriginalMemory; club: var Club; count: int) =
  ## Name the first players of the squad for as many shirts.
  club.continent = none(Continent)
  club.nation = some(england)
  club.emptyShirts
  club.takeFormation(0)
  for shirt in 1 .. count: club.shirts[shirt].wearer = club.squad[shirt - 1]
  for shirt in 1 .. count:
    let id = club.shirts[shirt].wearer.get
    var player = memory.readPlayer(id)
    player.daysInjured = 0
    player.hasWorkPermit = true
    player.bans.reset
    player.isOnLoan = false
    player.club = some(arsenal)
    memory.writePlayer(id, player)

proc change(memory: OriginalMemory; club: Club; shirt: int; change: proc (player: var Footballer)) =
  let id = club.shirts[shirt].wearer.get
  var player = memory.readPlayer(id)
  player.change
  memory.writePlayer(id, player)

proc nobody(memory: OriginalMemory; club: var Club) = memory.nameTeam(club, 0)

proc tooFew(memory: OriginalMemory; club: var Club) = memory.nameTeam(club, 5)

proc notAll(memory: OriginalMemory; club: var Club) =
  ## Enough to play, but some shirts are free. Nobody has made anybody captain.
  memory.nameTeam(club, 9)
  club.isCaptainChosen = false

proc manyCannotPlay(memory: OriginalMemory; club: var Club) =
  ## Everything that can keep a player from the match, but for what `answerFor` says.
  memory.nameTeam(club, 13)
  let opponent = memory.findArsenalsMatch.teams[awaySide]
  let other = if opponent == arsenal: memory.findArsenalsMatch.teams[homeSide] else: opponent
  memory.change(club, 1) do (player: var Footballer):
    player.isOnLoan = true
    player.loanClub = some(other)
  memory.change(club, 2) do (player: var Footballer): player.daysInjured = 12
  memory.change(club, 3) do (player: var Footballer): player.hasWorkPermit = false
  memory.change(club, 4) do (player: var Footballer): player.bans[domesticBan] = Ban(matches: 1)
  memory.change(club, 5) do (player: var Footballer): player.bans[domesticBan] = Ban(matches: 3)
  memory.change(club, 6) do (player: var Footballer):
    player.isOnLoan = true
    player.loanClub = some(arsenal)
    player.club = some(other)

proc likeCountry(memory: OriginalMemory; club: var Club) =
  ## The club is a national team, and everybody plays for his own club today.
  memory.nameTeam(club, 12)
  club.continent = some(europe)

const troubles: array[5, Trouble] = [nobody, tooFew, likeCountry, manyCannotPlay, notAll]

func answerFor(id, period: int; answers: openArray[int32]): int32 =
  ## Give a few players an answer, and all others 0.
  if id mod period < answers.len: answers[id mod period] else: 0

proc excuseSome(player: player.Player): ref bool =
  ## Let some players be with their country or barred from the cup, as long as the result is true.
  ## Which ones depends only on their numbers.
  let isOn = new bool
  for (address, period, answers) in [(isAwayAt, 5, @[1'i32]), (cupBarAt, 3, @[1'i32, 2])]:
    let (period, answers) = (period, answers)
    player.computer.onReaching(address, proc (computer: Computer) =
      if not isOn[]: return
      let id = int(computer.processor[eax] and 0xFFFF)
      computer.processor[eax] = cast[uint32](answerFor(id, period, answers))
      computer.returnFromRoutine)
  isOn

proc loseMany(memory: OriginalMemory; team: ClubId) =
  ## Injure nearly everybody, and let nobody be made up for them.
  for i, id in memory.readClub(team).squad:
    if id.isNone or i < 5: continue
    var player = memory.readPlayer(id.get)
    player.daysInjured = 100
    memory.writePlayer(id.get, player)
  memory.write(isFilledAt + uint32(team), 1'u8)

proc sellHalf(memory: OriginalMemory; team: ClubId) =
  ## Let every other player of a team belong to Arsenal.
  for i, id in memory.readClub(team).squad:
    if id.isNone or i mod 2 == 0: continue
    var player = memory.readPlayer(id.get)
    player.club = some(arsenal)
    memory.writePlayer(id.get, player)

proc answer(pair: Pair; control: int; where: string): int {.discardable.} =
  ## Leave page after page in this way, up to the page of the team.
  result = 0
  while not pair.original.has(firstShirtControl):
    inc result
    let number = if pair.original.has(control): control else: doneControl
    if pair.press(number, where & ", page " & $result).isSome: return

proc compareColors(computer: Computer) {.gcsafe.} =
  ## Many combinations of the clubs that have different colors, in a league and in the Champions
  ## League.
  let memory = computer.memory
  let game = memory.readGame
  var clubs: seq[ClubId]
  var known: HashSet[array[2, Colors]]
  for id, club in game.clubs:
    if not known.containsOrIncl([club.homeColors, club.awayColors]): clubs.add id
  var contest = Contest(game: game, match: memory.readMatch)
  for i in countup(0, clubs.len * clubs.len - 1, colorStep):
    contest.match.competition = some(game.famous[if i mod 3 == 0: championsLeague else: worldCup])
    contest.match.teams[homeSide].club = some(clubs[i div clubs.len])
    contest.match.teams[awaySide].club = some(clubs[i mod clubs.len])
    memory.writeMatch(contest.match)
    computer.call(chooseColorsAt, noRegisters)
    let expected = memory.readMatch
    contest.chooseColors
    for side in MatchSide:
      if contest.match.teams[side].colors != expected.teams[side].colors:
        raise newException(Mismatch, "other colors for $1".format(contest.match.teams[side]))

suite "a match day":
  test "tells a person what is wrong with their team":
    var pair = newPair(mainMenu)
    pair.ignoresAnswers = true
    pair.goToFirstDay
    let match = pair.original.computer.memory.findArsenalsMatch
    pair.begin(playMatchAt, {eax: match.place}, "the team")
    var excuses: seq[ref bool]
    for player in [pair.original, pair.port]: excuses.add player.excuseSome
    for i, trouble in troubles:
      let now = "trouble " & $i
      for isOn in excuses: isOn[] = i == mostTrouble
      pair.act(now, proc (player: player.Player) =
        let memory = player.computer.memory
        var club = memory.readClub(arsenal)
        trouble(memory, club)
        memory.writeClub(arsenal, club))
      pair.press(doneControl, now)
      check pair.answer(noControl, now) > 0
    pair.press(doneControl, "the last time")
    pair.watchToEnd("the match")
    pair.compareEverything(scratch = timesOfDay)

  test "tells a person whose players another team has named":
    for control in [noControl, yesControl]:
      var pair = newPair(mainMenu)
      pair.ignoresAnswers = true
      pair.goToFirstDay
      let match = pair.original.computer.memory.findOther
      for player in [pair.original, pair.port]:
        for team in match.teams: player.computer.memory.sellHalf(team)
      var hasEnded = pair.begin(playMatchAt, {eax: match.place}, "the match").isSome
      var pages = 0
      while not hasEnded:
        inc pages
        let isReport = pair.original.has(doneControl)
        if isReport: check control == yesControl
        let number = if isReport: doneControl else: control
        hasEnded = pair.press(number, "page " & $pages).isSome
      check pages == 2 # who wants the report of the match is not asked again
      pair.compareEverything(scratch = timesOfDay & arrowScratch)

  test "has a result even if a team has nobody to play":
    let pair = newPair(mainMenu)
    pair.goToFirstDay
    let match = pair.original.computer.memory.findOther
    for player in [pair.original, pair.port]: player.computer.memory.loseMany(match.teams[awaySide])
    pair.doBoth(proc (computer: Computer): seq[Note] =
      @[computer.playMatch(firstMatchDay.day, match.place)])
    # Here the original forgets to let later pages have photos of their own.
    pair.compareEverything(scratch = timesOfDay & @[(photoStaysAt, 1)])

  test "lets the teams wear different colors":
    let player = restore(matchDay, originalOnly)
    player.inComputer(compareColors)

  test "says who was signed too late, unless that is to stay as it was":
    let player = restore(matchDay)
    let memory = player.computer.memory
    var contest = Contest(game: memory.readGame, match: memory.readMatch)
    let side = contest.match.findSide(arsenal).get
    contest.clubOf(side).shirts[1].wearer = contest.clubOf(side).squad[0]
    for (saysTooLate, ending) in [(true, "Ineligible"), (false, "Cup Tied")]:
      let message = contest.describeObstacle(contest.game, side, 1, movedTooLate, saysTooLate)
      check message.title.endsWith(ending)
    player.close
