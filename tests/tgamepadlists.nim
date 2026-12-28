## A controller in the lists of a page: from row to row, to the ends, and from page to page.
##
## Needs nothing of the original.

import std/[options, sequtils]
import app/[controller, player_action]
import ui/[controls, mouse]
import suites

suite "a page that a shoulder button leads to":
  const
    (pageButtons, leftList, rightList) = (90, 100, 200) # numbers
    (listTop, rowHeight, listLength) = (100, 20, 5)

  func page(number, rowsLeft, rowsRight: int; name = "teams"): ShownPage =
    ## Two columns of teams with buttons below to turn the pages.
    result = ShownPage(number: number, opening: Opening(screen: name, start: some(leftList)))
    for (first, x, count) in [(leftList, 0, rowsLeft), (rightList, 300, rowsRight)]:
      for row in 0 ..< count:
        result.controls.add Control(number: first + row, x: x, y: listTop + row * rowHeight,
                                    width: 300, height: rowHeight)
    for i, turning in [backward, onward]:
      result.controls.add Control(number: pageButtons + i, x: 200 + 100 * i, y: 210, width: 100,
                                  height: 30, turning: some(turning))

  proc show(controller: var Controller; screen: var Screen; page: ShownPage): int =
    ## The number of what is selected when the page is there.
    screen.page = page
    for action in controller.rest(screen): screen.mouse = action.mouse
    controller.findSelected(screen).get.number

  proc push(controller: var Controller; screen: var Screen; button: GamepadButton) =
    for action in controller.press(screen, button): screen.mouse = action.mouse

  test "has the same row selected, or the last while there is no such row":
    var (controller, screen) = (Controller(), Screen())
    check controller.show(screen, page(1, listLength, listLength)) == leftList
    for button in [padRight, padDown, padDown, padDown]: controller.push(screen, button)
    controller.push(screen, padR1)
    check controller.show(screen, page(2, listLength, listLength)) == rightList + 3
    controller.push(screen, padR1)
    check controller.show(screen, page(3, listLength, 2)) == rightList + 1
    controller.push(screen, padR1)
    check controller.show(screen, page(4, 3, 0)) == leftList + 2
    controller.push(screen, padL1)
    check controller.show(screen, page(5, listLength, listLength)) == rightList + 3
    for button in [padL2, padR1]: controller.push(screen, button)
    check controller.show(screen, page(6, 3, 0)) == leftList + 2 # and not the nearest

  test "has the new row selected, if the player has gone to another":
    var (controller, screen) = (Controller(), Screen())
    discard controller.show(screen, page(1, listLength, listLength))
    for button in [padDown, padDown, padR1]: controller.push(screen, button)
    check controller.show(screen, page(2, 1, 0)) == leftList
    controller.push(screen, padR1)
    check controller.show(screen, page(3, listLength, 0)) == leftList + 2
    for button in [padUp, padL1]: controller.push(screen, button)
    check controller.show(screen, page(4, listLength, 0)) == leftList + 1

  test "has the same row selected if it has another name, but other new pages begin anew":
    var (controller, screen) = (Controller(), Screen())
    discard controller.show(screen, page(1, listLength, 0, "one table"))
    for button in [padDown, padR1]: controller.push(screen, button)
    check controller.show(screen, page(2, listLength, 0, "another table")) == leftList + 1
    controller.push(screen, padA)
    screen.mouse.buttons = {}
    check controller.show(screen, page(3, listLength, 0, "a team")) == leftList

suite "the triggers":
  func row(number, x, y: int; height = 20): Control =
    Control(number: number, x: x, y: y, width: 90, height: height)
  # Two columns with a row in the first that cannot be chosen, below a bar and above another.
  let screen = Screen(page: ShownPage(controls: @[
    row(1, 0, 10, height = 31), row(2, 0, 100), row(3, 0, 121, height = 21), row(4, 0, 163),
    row(5, 100, 100), row(6, 100, 121), row(9, 0, 400, height = 31)]))
  proc jump(x, y: int; button: GamepadButton): (int, int) =
    var (controller, screen) = (Controller(), screen)
    screen.mouse = MouseState(x: x, y: y)
    let mouse = controller.press(screen, button)[^1].mouse
    (mouse.x, mouse.y)

  test "go to the top and the bottom of the column that is selected":
    check jump(10, 130, padR2) == screen.page.controls[3].middle
    check jump(10, 170, padL2) == screen.page.controls[1].middle
    check jump(150, 105, padR2) == screen.page.controls[5].middle
    check jump(10, 105, padL2) == screen.page.controls[1].middle

  test "stay on what is in no list":
    for button in [padL2, padR2]: check jump(10, 15, button) == screen.page.controls[0].middle

suite "the directions in a list":
  # Two columns of teams, the second with a row less, and two buttons above and below.
  func row(number, x, y: int; width = 90): Control =
    Control(number: number, x: x, y: y, width: width, height: 20, isEntry: true)
  func button(number, x, y: int): Control =
    Control(number: number, x: x, y: y, width: 100, height: 30)
  let screen = Screen(page: ShownPage(controls: @[
    button(1, 0, 10), button(2, 100, 10), button(3, 0, 300), button(4, 100, 300),
    row(10, 0, 100), row(11, 0, 120), row(12, 0, 140), row(20, 100, 100), row(21, 100, 120)]))

  let lonely = Screen(page: ShownPage(controls: screen.page.controls.filterIt(it.isEntry)))

  proc walk(screen: Screen; start: int; buttons: varargs[GamepadButton]): seq[int] =
    ## The numbers of what is selected after each button.
    result = @[]
    var (controller, screen) = (Controller(), screen)
    let first = screen.page.controls.filterIt(it.number == start)[0].middle
    (screen.mouse.x, screen.mouse.y) = (first.x, first.y)
    for button in buttons:
      for action in controller.press(screen, button): screen.mouse = action.mouse
      result.add controller.findSelected(screen).get.number

  test "lead to the buttons beyond its ends":
    check screen.walk(11, padUp, padUp, padDown) == [10, 1, 10]
    check screen.walk(11, padDown, padDown, padUp) == [12, 3, 12]
    check screen.walk(21, padDown) == [4] # and not to the longer column

  test "go from one end to the other where nothing is beyond":
    check lonely.walk(10, padDown, padDown, padDown) == [11, 12, 10]
    check lonely.walk(20, padUp, padUp, padUp) == [21, 20, 21]
    check screen.walk(10, padRight, padRight) == [20, 10] # the buttons are above and below
    check screen.walk(11, padLeft, padLeft) == [21, 11]
    var other = screen
    other.page.controls.add Control(number: 5, x: 200, y: 130, width: 40, height: 30)
    check other.walk(10, padRight, padRight) == [20, 5]

  test "lead to the next column also from a row that it does not have":
    check screen.walk(12, padRight) == [21]

  test "do not go around among buttons":
    check screen.walk(2, padRight) == [2]
    check screen.walk(3, padDown) == [3]
