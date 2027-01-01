## Single pages of ChampyToo against the original's.

import std/[options, sequtils, strutils]
import helpers/[pairs, player, prepared_teams, states, suites, walks]
import host/[addresses, computer, devices, page_display, processor, slots]
import app/player_input
import io/texts
import original_saves/[game_reader, original_memory]
import sim/clubs/finances
import ui/[display, wording]
import sim/games except Player

# --- Messages ---
# The pages with a message and with a question, against the original's.

const
  (headingAt, titleAt, textAt) = (messagePlace, messagePlace + 0x100, messagePlace + 0x200)
  longText = "This text is about as long as the longest ones of the game, so that it needs " &
             "several rows of a page. >Is this a paragraph of its own ? Yes, it is !  >And another."
  allAnswers = [0, 1, 2, -2] ## for the last, the original waits elsewhere

proc write(memory: OriginalMemory; title, text: string) =
  for (place, words) in [(headingAt, "Heading"), (titleAt, title), (textAt, text)]:
    memory.writeBytes(place, words & "\0")
  memory.write(colorsAt[0], 0x81'u16)
  memory.write(colorsAt[1], 0x88'u16)

proc open(pair: Pair; listing: Address; answers: int; where: string): bool =
  ## Whether the page has already closed.
  pair.begin(listing, {eax: int(headingAt), edx: int(titleAt), ebx: int(textAt), ecx: answers},
             where).isSome

proc compare(state: State; listing: Address; title, text: string; answers: int) =
  let where = title & ", " & $answers
  var pair = newPair(state, proc (memory: OriginalMemory) = memory.write(title, text))
  pair.ignoresAnswers = answers notin [1, 2] # nobody has given one
  let isClosed = pair.open(listing, answers, where)
  check isClosed == (answers notin [1, 2])
  if answers == 1: check pair.press(doneControl, where).isSome
  elif answers == 2: check pair.press(yesControl, where).isSome
  if answers notin [1, 2]: pair.comparePages(where)
  pair.compareEverything

suite "messages":
  test "of the original are told on ChampyToo's page":
    for answers in allAnswers:
      compare(mainMenu, messageAt, "Title", longText, answers)
      compare(mainMenu, messageAt, "", longText, answers)
      compare(mainMenu, lineAt, "Title", "A line", answers)
      compare(created, lineAt, "", "A line", answers)

const
  (progressAt, allProgressAt) = (0xA06D50'u32.listed, 0xA06EE8'u32.listed)
    ## how much is done, and of how much
  allProgress = 123 ## for a new game

proc compareProgress(done: int) =
  ## The bar that the original has while it makes a new game, and ChampyToo also elsewhere.
  let where = $done & " steps"
  var pair = newPair(mainMenu, proc (memory: OriginalMemory) = memory.write("Title", "A line"))
  pair.ignoresAnswers = true # nobody has given one
  check pair.open(lineAt, 0, where)
  if not pair.isAlone:
    let computer = pair.original.computer
    computer.memory.write(progressAt, uint32(done - 1)) # It counts this step first.
    computer.memory.write(allProgressAt, uint32(allProgress))
    discard computer.call(showProgressAt, {eax: 0, edx: 0})
  pair.ours.computer.newHostDisplay.showProgress(done / allProgress)
  pair.comparePages(where)

suite "progress":
  test "is shown with the original's bar":
    for done in [1, 30, 62, 99]: compareProgress(done) # Then the original's bar stays as it is.

# --- Typing ---
# Typing a text on ChampyToo's page against the original's.

const
  places = [messagePlace, messagePlace + 0x100, messagePlace + 0x200]
  request = TextRequest(title: "A Title", prompt: "Please enter something", mostLetters: 8,
                        text: "Goal")

proc open(player: Player) =
  let answer = new Option[int32]
  player.answer = answer
  player.perform(proc () = answer[] = some(player.computer.call(typingAt,
    {eax: int(places[0]), edx: int(places[1]), ebx: request.mostLetters, ecx: 0},
    int(places[2]))))

proc openTyping(state: State): Pair =
  ## Both with the page open.
  result = newPair(state, proc (memory: OriginalMemory) =
    for i, text in [request.title, request.prompt, request.text]:
      memory.writeBytes(places[i], text & "\0"))
  result.ignoresAnswers = true # the places of the texts
  result.act("the page", open)

proc press(pair: Pair; key: uint16): Answer {.discardable.} =
  pair.act("key " & $key, proc (player: Player) =
    player.computer.input.pressKey(key)
    player.wait)

proc press(pair: Pair; key: SpecialKey): Answer {.discardable.} = pair.press(key.toBios)

proc press(pair: Pair; letters: string) =
  for letter in letters: pair.press(uint16(letter))

proc readText(player: Player): string =
  ## What a page has returned.
  player.computer.memory.readText(cast[Address](player.answer[].get))

proc check(pair: Pair; text: string) =
  ## Both have returned this text.
  for player in [pair.original, pair.ours]: check player.readText == text
  pair.compareEverything

suite "typing":
  test "changes a text that is there":
    let pair = openTyping(mainMenu)
    pair.press("s A~!x")
    for _ in 1 .. 2: pair.press(backspaceKey)
    pair.press("345")
    require pair.press(enterKey).isSome
    pair.check("Goals 34")

  test "can empty a text and give it up":
    let pair = openTyping(created)
    for _ in 1 .. 6: pair.press(backspaceKey)
    pair.press("MWWWW")
    require pair.press(escapeKey).isSome
    pair.check("MWWWW")

  test "goes on while the mouse moves over the text":
    let pair = openTyping(mainMenu)
    for (x, y) in [(320, 245), (300, 240), (5, 5), (639, 479), (330, 250)]:
      pair.act("the mouse at " & $x, proc (player: Player) =
        player.moveMouse(MouseState(x: x, y: y))
        player.wait)
      pair.press("a")
    pair.act("a click", proc (player: Player) = player.click(320, 250, rightButton))
    require pair.press(enterKey).isSome
    pair.check("Goalaaaa")

# --- Money ---
# Amounts of money are written as in the original.

const
  otherPound = "œ" ## the fonts have the sign in two places
  describePriceAt = 0x1D970'u32 ## of an amount on the stack; returns where the text is
  roundDownAt = 0x1DA5C'u32 ## of an amount on the stack; leaves the result in its place
  stepsToRound = [100.0, 1e3, 1e4, 2.5e4, 1e5, 2.5e5, 1e6, 1e7, 5e7, 2e8, 5e8]
  mostSteps = 60
  someAmounts = [0.0, 1, 100, 999, 1000, 1500, 9999, 25_000, 99_999, 100_000, 999_999, 1_000_000,
             1_000_999, 1_001_000, 1_010_000, 1_050_000, 1_200_000, 1_250_000, 2_345_678,
             10_000_000, 12_500_000, 999_999_999, 1_000_000_000, 1_050_000_000, 0.5, 1234.75]

proc describe(player: Player; amount: float): string =
  ## What the original writes for an amount.
  let found = new string
  player.perform(proc () =
    let halves = cast[array[2, int32]](amount)
    let place = player.computer.call(describePriceAt, noRegisters, int(halves[0]), int(halves[1]))
    found[] = player.computer.memory.readText(uint32(place)).decode)
  found[].replace(otherPound, "£")

proc roundAll(player: Player; someAmounts: seq[float]): seq[float] =
  ## What the original makes of each amount.
  let found = new seq[float]
  player.perform(proc () =
    for amount in someAmounts:
      let halves = cast[array[2, int32]](amount)
      let computer = player.computer
      computer.call(roundDownAt, noRegisters, int(halves[0]), int(halves[1]))
      found[].add computer.memory.read(computer.processor[esp] - uint32(sizeof(float)), float64))
  found[]

suite "money":
  test "is shortened as in the original":
    let player = restore(mainMenu)
    for amount in someAmounts: check describePrice(amount) == player.describe(amount)

  test "is rounded down as in the original":
    # Amounts on a step too, and next to it, where a fraction could make the difference.
    var someAmounts: seq[float]
    for step in stepsToRound:
      for count in 0 .. mostSteps:
        for more in [0.0, 1, step / 2, step - 1]: someAmounts.add float(count) * step + more
    let rounded = restore(mainMenu).roundAll(someAmounts)
    for i, amount in someAmounts:
      checkpoint $amount
      check roundDown(amount) == rounded[i]

# --- Choosing a team ---
# ChampyToo's page for choosing a team against the original's.

const
  kindAt = spareMemory
  nothing = 0xFFFF
  kindCount = 7
  firstKindControl = 80
  secondPageControl = 51
  somePlayerNumber = 1
  countryCount = 9
  mostCountries = 3 ## that the game lets be played at once
  divisionCodeCount = 79
  divisionCount = 24
  managerAt = 0x25'u32 ## in the record of a club
  england = ClubId(755)
  humanTeamsKind = 8'u8 ## which no button is for
  holidayAt = 0x18CDC2'u32.listed ## whether the first person is on holiday

proc ask(pair: Pair; kind: uint8; only, excluded: int; where: string): Answer =
  for player in [pair.original, pair.ours]: player.computer.memory.write(kindAt, kind)
  result = pair.begin(chooseTeamAt, {eax: int(kindAt), edx: only, ebx: excluded}, where)
  if result.isSome: require pair.isSame(kindAt, 1)

proc followRequest(pair: Pair; kind: uint8; only, excluded: int) =
  ## Ask for a team, look at the second page of the list, and choose the last team on it.
  let where = "kind " & $kind & " only " & $only & " except " & $excluded
  var answer = pair.ask(kind, only, excluded, where)
  if answer.isNone and pair.original.has(secondPageControl):
    answer = pair.press(secondPageControl, where & ", second page")
  if answer.isNone:
    let last = pair.original.controlNumbers.filterIt(it < 45).max
    require pair.press(last, where & ", a team").isSome
    require pair.isSame(kindAt, 1)

proc checkRequests(pair: Pair) =
  ## All that the original's own pages ask for.
  for (only, excluded) in [(nothing, nothing), (0, int(arsenal)), (1, int(arsenal)), (1, nothing)]:
    pair.followRequest(1, only, excluded)
  pair.followRequest(0, nothing, somePlayerNumber)

proc checkKinds(pair: Pair; where: string) =
  ## Go through the buttons for the kinds of teams, and leave.
  discard pair.ask(1, nothing, nothing, where)
  for i in 0 ..< kindCount:
    pair.press(firstKindControl + i, where & ", button " & $i)
    if pair.original.has(secondPageControl):
      pair.press(secondPageControl, where & ", second page of button " & $i)
  require pair.press(doneControl, where & ", done").isSome

suite "the choice of a team":
  test "is the original's in England":
    let pair = newPair(mainMenu)
    pair.checkKinds("England")
    pair.checkRequests
    pair.compareEverything

  test "is the original's in other countries":
    for first in countup(0, countryCount - 1, mostCountries):
      let pair = newPair(mainMenu, proc (memory: OriginalMemory) =
        for i in 0 ..< countryCount:
          memory.write(playedAt + uint32(i), uint8(i in first ..< first + mostCountries))
        for i in 0 ..< divisionCodeCount:
          memory.write(competitionNumbersAt + uint32(i), uint8(i mod divisionCount)))
      pair.checkKinds("countries from " & $first)
      pair.close

  test "is the original's for managers on holiday and of national teams":
    let onHoliday = newPair(mainMenu, proc (memory: OriginalMemory) = memory.write(holidayAt, 1'u8))
    onHoliday.checkRequests
    onHoliday.close
    let leading = newPair(mainMenu, proc (memory: OriginalMemory) =
      let manager = memory.read(arsenal.placeOf.address + managerAt, int16)
      memory.write(england.placeOf.address + managerAt, manager))
    leading.checkKinds("leading England")
    leading.followRequest(humanTeamsKind, nothing, nothing)
    leading.close

# --- Careers of managers ---
# ChampyToo's page of a manager's career against the original's.

type Fact = tuple[event: int; numbers: seq[float]]

const
  pageOpened: Part = (0xA06060'u32, 4) ## the time when that was, which can be a moment later
  (topics, previousPage, nextPage) = (10, 20, 21)

  jobs = @[(0, @[592.0, 0]), (0, @[592.0, -1]), (1, @[592.0]), (2, @[592.0])]
  others = @[(6, @[0.0, 1]), (6, @[0.0, 2]), (6, @[1.0, 3]), (6, @[2.0, 11]), (6, @[3.0, 24]),
             (6, @[0.0, 111]), (7, @[0.0]), (8, @[1.0]), (13, @[0.0]), (14, @[2.0]),
             (15, @[0.0]), (15, @[1234.0])]
  # A deal: the numbers of two names, the other club, how the player went and what was paid.
  deals = @[@[1.0, 2, 620, 0, 0, 0, 0], @[40.0, 50, 620, 1, 1_250_000, 0, 0],
            @[41.0, 51, 607, 2, 750_000, 1, 0], @[42.0, 52, 592, 3, 0, 0, 0],
            @[43.0, 53, 1843, 4, 0, 0, 0], @[44.0, 54, 1843, 5, 100, 1, 2],
            @[45.0, 55, 620, 0, 3000, 0, 1]]

proc note(player: Player; team: ClubId; facts: seq[Fact]) =
  ## Let the original write notes, some of them in later seasons.
  player.perform(proc () =
    let memory = player.computer.memory
    for i, (event, numbers) in facts:
      if i mod 4 == 3:
        memory.write(seasonCountAt, memory.read(seasonCountAt, uint8) + 1)
        memory.write(todaysYearAt, memory.read(todaysYearAt, uint8) + 1)
      var arguments = @[int(team), event]
      for number in numbers & newSeq[float](9 - numbers.len): arguments.add number.halves
      player.computer.call(noteInCareerAt, noRegisters, arguments))

proc read(manager: ManagerId; team: ClubId; facts: seq[Fact]; prepare = leadCountry) =
  ## Go through all pages about a manager.
  var pair = newPair(mainMenu, prepare)
  pair.ignoresAnswers = true
  if facts.len > 0: discard pair.act("notes", proc (player: Player) = player.note(team, facts))
  pair.begin(showCareerAt, {eax: int(manager)}, "the page")
  for topic in countdown(topics - 1, 0):
    let where = "topic " & $topic
    pair.press(topic, where)
    pair.press(previousPage, where & ", nothing before")
    if topic == 0 and facts.len > 0:
      for page in 1 .. facts.len div 15: pair.press(nextPage, where & ", next page")
      pair.press(nextPage, where & ", nothing after")
      pair.press(previousPage, where & ", back")
  pair.press(doneControl, "done")
  pair.compareEverything(pointerScratch & pageOpened)

proc findCups(game: Game): seq[Fact] =
  ## Each way to leave a cup or to go on.
  result = @[]
  for famous in [faCup, charityShield, worldCupQualifiers, europeanQualifiers, uefaCup,
                 championsLeague, scottishCup]:
    let cup = game.famous[famous]
    for round in 0 ..< game.competitions[cup].rounds.len:
      for event in [3, 4]: result.add (event, @[float(int(cup)), float(round)])
    result.add (5, @[float(int(cup))])

proc findForeignName(memory: OriginalMemory): int =
  ## The number of the first name with a letter that English does not have.
  result = 0
  while memory.readText(memory.readNameText(result)).allIt(it < '\x80'): inc result

proc findNamed(game: Game): ClubId =
  ## A team whose short name is another than its long one.
  for id, club in game.clubs:
    if club.manager.isSome and club.englishShortName != club.englishLongName: return id
  raise newException(KeyError, "there is no such team")

proc compareAll() =
  let memory = restore(mainMenu).computer.memory
  let game = memory.readGame
  let manager = game.clubs[arsenal].manager.get
  let foreign = float(memory.findForeignName)
  var players: seq[Fact] = @[(12, @[foreign, foreign, 620, 4, 0, 0, 0])]
  for deal in deals:
    for event in [11, 12]: players.add (event, deal)
  read(manager, arsenal, jobs & others & players)
  read(manager, arsenal, game.findCups)
  let nation = game.findCountry
  read(game.clubs[nation].manager.get, nation, jobs)
  let named = game.findNamed
  let team = float(int(named))
  read(game.clubs[named].manager.get, named,
       @[(0, @[team, 0.0]), (1, @[team]), (2, @[team]), (11, @[1.0, 2, team, 0, 100, 0, 0]),
         (12, @[1.0, 2, team, 5, 100, 0, 0]), (12, @[1.0, 2, team, 1, 100, 0, 0])])

proc compareOthers() =
  ## Those about whom nothing is known, with a club and without.
  let game = restore(mainMenu).computer.memory.readGame
  read(game.clubs[chelsea].manager.get, chelsea, @[])
  for id, manager in game.managers.items:
    if manager.club.isNone and manager.nationalTeam.isNone and manager.secondName != "":
      read(ManagerId(id), arsenal, @[])
      return

suite "the career of a manager":
  test "is told as in the original": compareAll()
  test "is as empty as in the original": compareOthers()
