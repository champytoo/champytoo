## The page that tells how the game is controlled, for each of the devices that can do it.

import std/options
import controls, languages, page, page_parts, preferences, wording

type
  InputHelp* = object
    device*: InputDevice ## which the page is about
    controller*: ControllerLayout
    touch*: TouchInput
    isMac*: bool ## Its keyboard has no Delete key, and the system uses Ctrl with the arrows.
  HelpRow = tuple[input, result: string] ## `<` and `>` mark the names of keys and the like.
  NamedButton* = enum
    lowerButton, rightHandButton, leftHandButton, upperButton, leftShoulder, rightShoulder,
    leftTrigger, rightTrigger, selectButton, startButton

const
  (devicesBar, tableArea) = (area(32, 97, 340, 21), area(32, 123, 576, 299))
  switchArea = area(378, 97, 230, 21)
  (swapTarget*, touchTarget*) = (10, 11)
  mostRows = 15
  tableWeights = [3, 5]
  rowMargin = 5

  # What the buttons in these places are called. A controller that the system does not know most
  # likely has the letters that nearly all of them have.
  buttonNames: array[ControllerKind, array[NamedButton, Text]] = [
    otherController: [english"A", english"B", english"X", english"Y", english"L1", english"R1",
                      english"L2", english"R2", english"Select", english"Start"],
    xboxController: [english"A", english"B", english"X", english"Y", english"LB", english"RB",
                     english"LT", english"RT", english"View", english"Menu"],
    playStationController: [english"Cross", english"Circle", english"Square", english"Triangle",
                            english"L1", english"R1", english"L2", english"R2",
                            english"Create/Share", english"Options"],
    nintendoController: [english"B", english"A", english"Y", english"X", english"L", english"R",
                         english"ZL", english"ZR", english"Minus", english"Plus"],
    steamController: [english"A", english"B", english"X", english"Y", english"L1", english"R1",
                      english"L2", english"R2", english"View", english"Menu"]]

func nameOf*(controller: ControllerLayout; button: NamedButton): string =
  ## What is printed on the button that does what this one does if none are swapped.
  let printed = if not controller.isSwapped: button else:
    case button
    of lowerButton: rightHandButton
    of rightHandButton: lowerButton
    of leftHandButton: upperButton
    of upperButton: leftHandButton
    else: button
  buttonNames[controller.kind][printed].tr

func listMouseRows(): seq[HelpRow] =
  @[(tr"<Left click>", tr"Choose something. During a match: pause it"),
    (tr"<Left click> an empty shirt box", tr"Give the player the lowest free number"),
    (tr"<Right click> an empty shirt box", tr"The same, but from 12 on"),
    (tr"<Right click> a shirt number", tr"Take it away"),
    (tr"<Right click> Done", tr"On the main menu: go on by one day only"),
    (tr"<Right click> and <drag> a player", tr"Choose where he runs from his position"),
    (tr"Turn <scroll wheel>", tr"Turn pages and tabs. On an amount: change it"),
    (tr"<Back button>", tr"Go back. While the days go by: to the main menu")]

func listTouchRows(): seq[HelpRow] =
  @[(tr"<Tap>", tr"Choose something. During a match: pause it"),
    (tr"<Tap> an empty shirt box", tr"Give the player the lowest free number"),
    (tr"<Hold> an empty shirt box", tr"The same, but from 12 on"),
    (tr"<Hold> a shirt number", tr"Take it away"),
    (tr"<Hold> Done for half a second", tr"On the main menu: go on by one day only"),
    (tr"<Hold> and <drag> a player", tr"Choose where he runs from his position"),
    (tr"<Swipe> left or right", tr"Turn the pages"),
    (tr"<Swipe> during a match", tr"To the right: faster. To the left: slower"),
    (tr"<Back gesture>", tr"Go back. While the days go by: to the main menu")]

func listKeyboardRows(isMac: bool): seq[HelpRow] =
  @[(tr"<Arrows>", tr"Go from button to button"),
    ((if isMac: tr"<Shift> and <arrows>" else: tr"<Ctrl> and <arrows>"),
        tr"Drag a player or a shirt number"),
    (tr"<Ctrl>", tr"Choose what is selected. During a match: pause it"),
    (tr"<Alt> or <Backspace>", tr"Right click. On a button with arrows: go back"),
    (tr"<Alt> on Done", tr"On the main menu: go on by one day only"),
    (tr"<Enter>", tr"Done. On the main menus: what is selected"),
    ((if isMac: tr"<Delete>, or <Fn> and <Backspace>" else: tr"<Delete>"), tr"Go back"),
    (tr"<Escape>", tr"To the main menu, also while the days go by"),
    (tr"<M>", tr"The same, but only while the days go by"),
    (tr"<Page Up>, <Page Down>", tr"Turn pages and tabs, or change a minimum"),
    (tr"<Home>, <End>", tr"Top or bottom of a list, or change a maximum"),
    (tr"<Space bar>, <+> and <->", tr"Change the speed of a match"),
    ("<*>", tr"Quit to the first menu"),
    (tr"<F11>, or <Alt> and <Enter>", tr"Fill the screen, or go back to a window"),
    (tr"<F12>", tr"Take a screenshot")]

func listControllerRows(controller: ControllerLayout): seq[HelpRow] =
  func name(button: NamedButton): string = "<" & controller.nameOf(button) & ">"
  func both(one, other: NamedButton): string = one.name & ", " & other.name
  @[(tr"<Directional pad>", tr"Go from button to button"),
    (tr"<Up>, <down> in a text", tr"Change the letter"),
    (tr"<Right>, <left> in a text", tr"Add a letter, or delete one"),
    (tr"<Left stick>", tr"Move the pointer"),
    (lowerButton.name, tr"Choose what is selected. During a match: pause it"),
    (tr("{button} and a <direction>", button = lowerButton.name),
        tr"Drag a player or a shirt number"),
    (rightHandButton.name, tr"Go back"),
    (leftHandButton.name, tr"Right click. On a button with arrows: go back"),
    (tr("{button} on Done", button = leftHandButton.name),
        tr"On the main menu: go on by one day only"),
    (upperButton.name, tr"Done. On the main menus: what is selected"),
    (both(leftShoulder, rightShoulder), tr"Turn pages and tabs, or change a minimum"),
    (both(leftTrigger, rightTrigger), tr"Top or bottom of a list, or change a maximum"),
    (selectButton.name, tr"Change the speed of a match"),
    (startButton.name, tr"To the main menu, also while the days go by"),
    (tr("{select} and {start}", select = selectButton.name, start = startButton.name),
     tr"Quit to the first menu")]

func addSwitch(page: var Page; number: int; text, value: string; hasArrows = false) =
  ## Something about a device that the player can change.
  page.addButton(switchArea, [text & ": " & value], some(number), style(tiny, silver),
                 box(darkBlue))
  if hasArrows: page.addArrows(switchArea, darkBlue, lighter = 4)

func addSwitch(page: var Page; help: InputHelp) =
  case help.device
  of controllerDevice:
    let buttons = case help.controller.kind
      of playStationController: tr"Swap Cross/Circle and Square/Triangle"
      of otherController, xboxController, nintendoController, steamController: tr"Swap A/B and X/Y"
    page.addSwitch(swapTarget, buttons, onOrOff(help.controller.isSwapped))
  of touchDevice: page.addSwitch(touchTarget, tr"Touch input", help.touch.trName,
                                  hasArrows = true)
  of mouseDevice, keyboardDevice: discard

func inputHelpPage*(lettering: Lettering; title: string; sections: Sections;
                    help: InputHelp): Page =
  ## What the player can do with one device, on a page that also has other sections. The target of
  ## the button for each device is its place.
  result = newPage(lettering)
  result.addTitle(title)
  let device = ord(help.device)
  result.addTabs(devicesBar, [(ord(mouseDevice), @[tr"Mouse"]),
                              (ord(keyboardDevice), @[tr"Keyboard"]),
                              (ord(controllerDevice), @[tr"Controller"]),
                              (ord(touchDevice), @[tr"Touchscreen"])], device)
  result.addSections(sections)
  result.addSwitch(help)
  let rows = case help.device
             of mouseDevice: listMouseRows()
             of keyboardDevice: listKeyboardRows(help.isMac)
             of controllerDevice: listControllerRows(help.controller)
             of touchDevice: listTouchRows()
  let places = tableArea.rows(mostRows)
  result.addShade(area(tableArea.x, tableArea.y, tableArea.width, rows.len * places[0].height))
  for i, row in rows:
    let cells = area(places[i].x + rowMargin, places[i].y, places[i].width - 2 * rowMargin,
                     places[i].height).columns(tableWeights)
    result.writeMarked(cells[0], row.input, style(medium, white), marked = softYellow)
    result.writeLeft(cells[1], row.result, style(medium, silver))
  result.addDone
