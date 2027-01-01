## ChampyToo's display without the original: what a script does has to give the right answers, at
## the right time.

import std/[options, sequtils, strutils, times]
import helpers/[invented_worlds, own_display, suites]
import app/[photos, player_input, shown_game, window_display]
import play/menus/menus
import sim/[calendar, games, lists]
import sim/transfers/deals
import ui/[areas, bids, controls, display, lettering, messages, page, page_parts, pictures, typing]

type CountingGame = ref object of ShownGame
  ## Notes which pages the display opens.
  opened: seq[string]
  now: Date
  isEmpty: bool ## nobody leads a team

const
  (one, other) = (area(100, 100, 60, 30), area(300, 200, 60, 30))
  someClub = ClubId(592)
  somePlayer = PlayerId(77)
  second = initDuration(seconds = 1)

method openClub(shown: CountingGame; club: ClubId): bool =
  shown.opened.add "club " & $club
  true

method openPlayer(shown: CountingGame; player: PlayerId) = shown.opened.add "player " & $player

method today(shown: CountingGame): Option[Date] = some(shown.now)

method isUnattended(shown: CountingGame): bool = shown.isEmpty

func button(number: int; area: Area; box = some(box(green))): Target =
  Target(number: number, area: area, box: box)

proc newStudio(game = ShownGame()): Studio = newStudio(game, inventedFolder)

proc show(studio: Studio; targets: varargs[Target]) =
  var page = newPage(studio.display.lettering, Photo(file: "gen_3.pcx"))
  for target in targets:
    if target.box.isSome: page.addBox(target.area, target.box.get)
    page.targets.add target
  studio.display.show(page)

proc askBelowClubs(studio: Studio; names: seq[Target]): seq[int] =
  ## What clicks on two names say when the pages of two clubs are open.
  var answers: seq[int]
  studio.display.whileOpen(clubPages, proc () =
    studio.display.whileOpen(clubPages, proc () =
      studio.show(names)
      for area in [one, other]: studio.script.click(area)
      answers.add studio.display.ask))
  answers

suite "ChampyToo's display":
  test "answers with what is clicked, by which button and on which half":
    let studio = newStudio()
    studio.show(button(4, one), button(5, other))
    studio.script.click(other, rightButton)
    check studio.display.ask == 5
    check studio.display.wasRightButton
    check studio.display.wasLeftHalf
    studio.script.move(320, 50, {leftButton}) # where nothing is
    studio.script.move(155, 110, {leftButton}) # pressed on the way
    studio.script.move(155, 110)
    check studio.display.ask == 4
    check not studio.display.wasRightButton
    check not studio.display.wasLeftHalf
    check studio.script.isOver

  test "goes back on a button with arrows also with a right click on its right half":
    let studio = newStudio()
    var page = newPage(studio.display.lettering)
    page.addButton(one, [""], some(4), style(tiny, white), box(gray))
    page.addArrows(one, gray)
    studio.display.show(page)
    const right = area(one.x + one.width div 2 + 2, one.y, one.width div 2 - 2, one.height)
    for (button, step) in {leftButton: 1, rightButton: -1}:
      studio.script.click(right, button)
      check studio.display.ask == 4
      check studio.display.stepOfClick == step

  test "refuses two buttons with the same number, but not one that takes the place of another":
    let studio = newStudio()
    expect ValueError: studio.show(button(4, one), button(4, other))
    studio.show(button(4, one))
    var page = newPage(studio.display.lettering)
    page.targets.add button(4, other)
    studio.display.change(page)
    studio.script.click(other)
    check studio.display.ask == 4

  test "lets a button look pressed until it is let go":
    let studio = newStudio()
    studio.show(button(4, one))
    studio.display.finish
    let before = studio.paint
    studio.script.move(120, 115, {leftButton})
    expect ScriptOver: discard studio.display.ask
    check studio.paint[] != before[]
    studio.script.move(120, 115)
    studio.display.waitForRelease
    studio.show(button(4, one))
    studio.script.click(one)
    check studio.display.ask == 4
    check studio.paint[] == before[]

  test "lets a button count again and again while it is held, if that is what it is for":
    let studio = newStudio()
    var steps = button(4, one)
    steps.repeats = true
    studio.show(steps, button(5, other))
    studio.display.finish
    let before = studio.paint
    studio.script.click(one)
    check studio.display.ask == 4 # a click counts once
    studio.script.move(120, 115, {leftButton})
    studio.script.move(120, 115, pause = initDuration(milliseconds = 600))
    studio.script.click(other)
    var answers: seq[int]
    while answers.len == 0 or answers[^1] == 4: answers.add studio.display.ask
    check answers == @[4, 4, 4, 5] # after 400, 480 and 560 milliseconds
    check studio.paint[] == before[]

  test "stops that when the pointer leaves the button":
    let studio = newStudio()
    var steps = button(4, one)
    steps.repeats = true
    studio.show(steps, button(5, other))
    studio.script.move(120, 115, {leftButton})
    studio.script.move(320, 215, {leftButton}, pause = initDuration(milliseconds = 450))
    studio.script.move(320, 215, pause = second)
    check studio.display.ask == 4
    expect ScriptOver: discard studio.display.ask

  test "does not take what is still held for a click on the next page":
    let studio = newStudio()
    studio.show(button(4, one))
    studio.script.move(110, 110, {leftButton})
    check studio.display.isPressed
    studio.show(button(5, one))
    studio.script.move(110, 110, pause = second)
    expect ScriptOver: discard studio.display.ask

  test "takes the Enter key, or a click anywhere if there is nothing else, for the button Done":
    let studio = newStudio()
    studio.show(button(4, one), button(doneTarget, other))
    studio.script.press(enterKey.code)
    check studio.display.ask == doneTarget
    studio.script.click(area(500, 400, 10, 10))
    expect ScriptOver: discard studio.display.ask
    studio.show(button(doneTarget, other))
    studio.script.click(area(500, 400, 10, 10))
    check studio.display.ask == doneTarget

  test "lets the Enter key decide nothing":
    # Whoever lets the days go by with it can suddenly be asked something.
    let measure = readGameFonts().measure
    let question = measure.messagePage(Photo(), Letter(title: "A Job", answers: yesOrNo))
    let studio = newStudio()
    var cancelling = newPage(measure)
    cancelling.addBar(bottomBar, [barButton(some(4), @["Offer"], tiny), cancelButton])
    cancelling.back = some(doneTarget)
    for (page, back) in [(question, noTarget), (cancelling, doneTarget)]:
      studio.display.show(page)
      for _ in 1 .. 3: studio.script.press(enterKey.code, pause = second)
      studio.script.press(backKey.code, pause = second)
      check studio.display.ask == back
      check studio.script.isOver

  test "does not sell a player with the Enter key":
    let world = newInventedWorld()
    template game: untyped = world.game
    let players = toSeq(game.players.items.pairs)
    let (id, player) = players.filterIt(it[1].club.isSome and not it[1].isContractOver)[0]
    for moment in BidMoment:
      let page = readGameFonts().measure.approachPage(game, ApproachView(
        player: PlayerId(id), team: player.club.get, moment: moment,
        bid: Bid(club: someClub, value: 1_000_000)))
      let studio = newStudio()
      studio.display.show(page)
      for _ in 1 .. 3: studio.script.press(enterKey.code, pause = second)
      studio.script.click(page.targets.filterIt(it.number == refuseTarget)[0].area, pause = second)
      check studio.display.ask == refuseTarget

  test "leaves a page by itself if nobody leads a team":
    let shown = CountingGame(isEmpty: true)
    let studio = newStudio(shown)
    studio.show(button(doneTarget, other))
    check studio.display.ask == doneTarget
    check studio.display.time == initDuration(milliseconds = 2500)
    studio.show(button(4, one))
    expect ScriptOver: discard studio.display.ask
    shown.isEmpty = false
    studio.show(button(doneTarget, other))
    expect ScriptOver: discard studio.display.ask

  test "does not wait longer than it should":
    let studio = newStudio()
    studio.show(button(4, one))
    check studio.display.askFor(some(5 * second)) == none(int)
    check studio.display.time == 5 * second
    studio.script.click(one, pause = second)
    check studio.display.askFor(some(5 * second)) == some(4)
    check studio.display.time == 6 * second
    studio.display.letPass(3 * second)
    check studio.display.time == 9 * second

  test "opens the page of a name before it answers, but not too many":
    let shown = CountingGame()
    let studio = newStudio(shown)
    var names = @[button(1, one, none(BoxColor)), button(2, other)]
    names[0].club = some(someClub)
    names[1].player = some(somePlayer)
    studio.show(names)
    for area in [one, other]: studio.script.click(area)
    check [studio.display.ask, studio.display.ask] == [1, 2]
    check shown.opened == ["club 592", "player 77"]
    check studio.askBelowClubs(names) == @[2]
    check studio.controls.mapIt(it.number) == [2]
    studio.display.letPlayersOpen(false)
    studio.script.click(other)
    check studio.display.ask == 2
    check shown.opened == ["club 592", "player 77", "player 77"]

  test "drags what can be dragged, to what wakes meanwhile":
    let studio = newStudio()
    var (shirt, place) = (button(1, one), button(2, other))
    (shirt.isDraggable, place.isResting) = (true, true)
    # Its middle counts, which is 20 to the right of the pointer: once only that is on the place,
    # and once only the pointer.
    for (x, target) in [(290, some(2)), (350, none(int))]:
      studio.show(shirt, place)
      studio.script.move(110, 110, {leftButton})
      check studio.display.ask == 1
      check studio.display.isDraggable(1)
      studio.script.move(x, 210, {leftButton})
      studio.script.move(x, 210)
      check studio.display.askWhereDropped(DragRanges(woken: 2 .. 2)) == target
      studio.display.finish
      check studio.controls.mapIt(it.number) == [1]
    check studio.script.isOver

  test "explains what the pointer is on":
    let studio = newStudio()
    var hint = button(3, one, none(BoxColor))
    hint.isHint = true
    studio.show(hint)
    check studio.display.look == none(int)
    studio.script.move(110, 110)
    check studio.display.look == some(3)
    check studio.display.look == some(3)
    studio.script.move(10, 10)
    check studio.display.look == none(int)

  test "takes a text":
    let studio = newStudio()
    for letter in "Goalx": studio.script.press(letter.code)
    for key in [backspaceKey, enterKey]: studio.script.press(key.code)
    check studio.display.askForText(TextRequest(title: "Title", mostLetters: 8)) == some("Goal")
    studio.script.press(escapeKey.code)
    check studio.display.askForText(TextRequest(title: "Title", mostLetters: 8)).isNone

  test "shows where the text ends, and two buttons that do the same as keys":
    let studio = newStudio()
    let request = TextRequest(title: "Title", prompt: "Name", mostLetters: 8, needsText: true)
    let shown = readGameFonts().measure.typingPage(Game(), request, keyboardHelp)
    check shown.back == some(giveUpTarget)
    check shown.strokes.anyIt(it.kind == lineStroke and it.color == softYellow)
    let original = readGameFonts().measure.typingPage(Game(), request, noHelp)
    check original.targets.len == 0
    check not original.strokes.anyIt(it.kind == lineStroke and it.color == softYellow)
    proc find(number: int): Area = shown.targets.filterIt(it.number == number)[0].area
    studio.script.click(find(doneTarget)) # not enough yet
    for letter in "Ada": studio.script.press(letter.code, pause = second)
    studio.script.click(find(doneTarget), pause = second)
    check studio.display.askForText(request) == some("Ada")
    studio.script.press('A'.code, pause = second)
    studio.script.click(find(giveUpTarget), pause = second)
    check studio.display.askForText(request).isNone
    check studio.script.isOver

  test "takes no empty text where one is needed":
    let studio = newStudio()
    for code in [enterKey.code, ' '.code, enterKey.code, 'x'.code, enterKey.code]:
      studio.script.press(code)
    let request = TextRequest(title: "Title", mostLetters: 8, needsText: true)
    check studio.display.askForText(request) == some(" x")
    studio.script.press(enterKey.code)
    check studio.display.askForText(TextRequest(title: "Title", mostLetters: 8)) == some("")

  test "says how to type with the device that was used last":
    let studio = newStudio()
    var looks: seq[ref pictures.Picture] = @[]
    for device in [keyboardDevice, controllerDevice, keyboardDevice]:
      studio.script.add PlayerInput(kind: deviceInput, device: device)
      studio.script.press('a'.code)
      expect ScriptOver:
        discard studio.display.askForText(TextRequest(title: "Title", mostLetters: 8))
      let help = if device == controllerDevice: controllerHelp(ControllerLayout())
                 else: keyboardHelp
      check studio.display.typingHelp == help
      looks.add studio.paint
    check looks[0][] == looks[2][]
    check looks[0][] != looks[1][]

  test "calls the buttons of a controller what is printed on them":
    for (kind, name) in [(xboxController, "<A>"), (playStationController, "<Cross>")]:
      let page = readGameFonts().measure.typingPage(Game(), TextRequest(), controllerHelp(
          ControllerLayout(kind: kind)))
      check page.strokes.anyIt(it.kind == textStroke and name & " is Done" in it.text)

  test "can leave out how to type on a keyboard, but not with a controller":
    let request = TextRequest(hidesKeys: true)
    for (help, isThere) in [(keyboardHelp, false), (controllerHelp(ControllerLayout()), true)]:
      let page = readGameFonts().measure.typingPage(Game(), request, help)
      check page.strokes.anyIt(it.kind == textStroke and " is Done" in it.text) == isThere

  test "asks questions":
    let studio = newStudio()
    for number in [1, 0]:
      let question = Message(title: "Title", text: "Really?")
      expect ScriptOver: discard studio.display.confirm(question)
      let place = studio.controls.filterIt(it.number == number)[0]
      studio.script.click(area(place.x, place.y, place.width, place.height))
      check studio.display.confirm(question) == (number == 1)

suite "the photos behind the pages":
  let photos = newStudio().display.photos

  test "are there and stay if another is missing":
    photos.choose(Photo(file: "gen_3.pcx"))
    photos.choose(Photo(file: "gen_43.pcx")) # which the game does not have
    check photos.current == "gen_3.pcx"
    photos.choose(Photo())
    check photos.current == "gen_3.pcx"
    check photos.load.picture.area == wholePage

  test "do not replace that of a match, but for some":
    photos.areFixed = true
    photos.choose(Photo(file: "gen_4.pcx"))
    check photos.current == "gen_3.pcx"
    photos.choose(Photo(file: "gen_5.pcx", isAlwaysShown: true))
    check photos.current == "gen_5.pcx"
    photos.areFixed = false

  test "are of national teams in the summer of a tournament":
    for (year, month, day, series) in [(1998, 6, 1, "int_"), (1998, 7, 15, "int_"),
                                       (1998, 7, 16, "gen_"), (1997, 6, 20, "gen_"),
                                       (1998, 5, 31, "gen_")]:
      photos.choose(anyPhoto, some(Date(year: year, month: month, day: day)))
      check photos.current.startsWith(series)
