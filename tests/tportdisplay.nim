## The port's display without the original: what a script does has to give the right answers, at the
## right time.
##
## Needs nothing of the original.

import std/[options, sequtils, strutils, times]
import app/[desk, keyboard, photos, window_display]
import mode/typing
import sim/[calendar, lists]
import ui/[areas, bars, controls, display, mouse, page, pictures]
import invented_files, port_display, scripts, suites

type CountingDesk = ref object of Desk
  ## Notes which pages the display opens.
  opened: seq[string]
  now: Date
  isEmpty: bool ## nobody leads a team

const
  (one, other) = (area(100, 100, 60, 30), area(300, 200, 60, 30))
  someClub = ClubId(592)
  somePlayer = PlayerId(77)
  second = initDuration(seconds = 1)

method openClub(desk: CountingDesk; club: ClubId): bool =
  desk.opened.add "club " & $club
  true

method openPlayer(desk: CountingDesk; player: PlayerId) = desk.opened.add "player " & $player

method today(desk: CountingDesk): Option[Date] = some(desk.now)

method isUnattended(desk: CountingDesk): bool = desk.isEmpty

func button(number: int; area: Area; box = some(box(green))): Target =
  Target(number: number, area: area, box: box)

proc newStudio(desk = Desk()): Studio = newStudio(desk, inventedFolder)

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

proc isAnsweredBeforeEscape(studio: Studio): bool =
  ## Does a page that is open above the front menu go on when the Escape key is pressed?
  var isAnswered = false
  studio.display.untilBack(proc () =
    studio.display.whileOpen(playerPages, proc () =
      studio.show(button(4, one))
      discard studio.display.ask
      isAnswered = true))
  isAnswered

suite "the port's display":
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
    studio.script.press(uint16(enterKey))
    check studio.display.ask == doneTarget
    studio.script.click(area(500, 400, 10, 10))
    expect ScriptOver: discard studio.display.ask
    studio.show(button(doneTarget, other))
    studio.script.click(area(500, 400, 10, 10))
    check studio.display.ask == doneTarget

  test "leaves a page by itself if nobody leads a team":
    let desk = CountingDesk(isEmpty: true)
    let studio = newStudio(desk)
    studio.show(button(doneTarget, other))
    check studio.display.ask == doneTarget
    check studio.display.time == initDuration(milliseconds = 2500)
    studio.show(button(4, one))
    expect ScriptOver: discard studio.display.ask
    desk.isEmpty = false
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
    studio.display.showPhoto(Photo(file: "gen_2.pcx"), second)
    check studio.display.time == 10 * second
    studio.script.press(uint16(' '), pause = second div 2)
    studio.display.showPhoto(Photo(file: "gen_2.pcx"), second)
    check studio.display.time == 10 * second + second div 2

  test "opens the page of a name before it answers, but not too many":
    let desk = CountingDesk()
    let studio = newStudio(desk)
    var names = @[button(1, one, none(BoxColor)), button(2, other)]
    names[0].club = some(someClub)
    names[1].player = some(somePlayer)
    studio.show(names)
    for area in [one, other]: studio.script.click(area)
    check [studio.display.ask, studio.display.ask] == [1, 2]
    check desk.opened == ["club 592", "player 77"]
    check studio.askBelowClubs(names) == @[2]
    check studio.controls.mapIt(it.number) == [2]
    studio.display.letPlayersOpen(false)
    studio.script.click(other)
    check studio.display.ask == 2
    check desk.opened == ["club 592", "player 77", "player 77"]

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
    for letter in "Goalx": studio.script.press(uint16(letter))
    for key in [backspaceKey, enterKey]: studio.script.press(uint16(key))
    check studio.display.letType(TextRequest(title: "Title", mostLetters: 8)) == "Goal"
    studio.script.press(uint16(escapeKey))
    check studio.display.askForText(TextRequest(title: "Title", mostLetters: 8)).isNone

  test "asks questions":
    let studio = newStudio()
    for number in [1, 0]:
      let question = Message(title: "Title", text: "Really?")
      expect ScriptOver: discard studio.display.confirm(question)
      let place = studio.controls.filterIt(it.number == number)[0]
      studio.script.click(area(place.x, place.y, place.width, place.height))
      check studio.display.confirm(question) == (number == 1)

  test "goes back to the front menu with the Escape key, from any page":
    let studio = newStudio()
    studio.script.press(uint16(escapeKey))
    check not studio.isAnsweredBeforeEscape
    check studio.display.openPages[playerPages] == 0
    studio.script.press(uint16(escapeKey)) # which now means nothing
    studio.show(button(4, one))
    expect ScriptOver: discard studio.display.ask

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
    for (year, month, day, series) in [(1998, 6, 1, "INT_"), (1998, 7, 15, "INT_"),
                                       (1998, 7, 16, "GEN_"), (1997, 6, 20, "GEN_"),
                                       (1998, 5, 31, "GEN_")]:
      photos.choose(anyPhoto, some(Date(year: year, month: month, day: day)))
      check photos.current.startsWith(series)
