## The page that tells how the game is controlled, for each of the devices that can do it.

import std/options
import controls, languages, page, page_parts

type
  InputHelp* = object
    device*: InputDevice ## which the page is about
    controller*: ControllerLayout
    isMac*: bool ## Its keyboard has no Delete key, and the system uses Ctrl with the arrows.
    pictureFolder*: string
  HelpRow = tuple[input, result: string]
  NamedButton* = enum
    lowerButton, rightHandButton, leftHandButton, upperButton, leftShoulder, rightShoulder,
    leftTrigger, rightTrigger, selectButton, startButton

const
  (devicesBar, tableArea) = (area(32, 97, 300, 21), area(32, 123, 576, 299))
  swapArea = area(345, 97, 263, 21)
  swapTarget* = 10
  mostRows = 14
  noteArea = area(32, 425, 576, 16)
  tableWeights = [5, 8]
  rowMargin = 6

  # What the buttons in these places are called. Nobody knows it of a controller that the system
  # does not know either, so there the places have to do.
  buttonNames: array[ControllerKind, array[NamedButton, Text]] = [
    otherController: [english"Lower button", english"Right button", english"Left button",
                      english"Upper button", english"L1", english"R1", english"L2", english"R2",
                      english"Select", english"Start"],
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
  @[(tr"Click a name", tr"See the page of a player or a team"),
    (tr"Hold - or +", tr"Go on counting"),
    (tr"Click a button with arrows", tr"Right half: the next one. Left half: the one before"),
    (tr"Click during a match", tr"Stop the match"),
    (tr"Drag a player on the pitch", tr"Give him another place"),
    (tr"Drag with the right button", tr"Show him where to run"),
    (tr"Drag a shirt number", tr"Give it to another player"),
    (tr"Click an empty shirt box", tr"Give the player the lowest free number"),
    (tr"Right click on an empty box", tr"The same, but from 12 on"),
    (tr"Right click on a shirt number", tr"Take it away")]

func listKeyboardRows(isMac: bool): seq[HelpRow] =
  @[(tr"Arrows", tr"Go from button to button"),
    (tr"Ctrl", tr"Press what is selected"),
    (tr"Alt or Backspace", tr"Right click. On a button with arrows: go back"),
    ((if isMac: tr"Shift and arrows" else: tr"Ctrl and arrows"),
        tr"Drag a player or a shirt number"),
    (tr"Enter", tr"Done. On the main menus: what is selected"),
    ((if isMac: tr"Delete, or Fn and Backspace" else: tr"Delete"), tr"Go back"),
    (tr"Escape", tr"Go back to the main menu"),
    (tr"Page Up, Page Down", tr"Turn the pages"),
    (tr"Home, End", tr"Go to the top or the bottom of a list"),
    (tr"Space bar", tr"Change the speed of a match"),
    ("*", tr"Quit to the first menu"),
    (tr"F9", tr"See the original's own pixels, or not"),
    (tr"F11, or Alt and Enter", tr"Fill the screen, or go back to a window"),
    (tr"F12", tr"Save a picture of the game")]

func listControllerRows(controller: ControllerLayout): seq[HelpRow] =
  func name(button: NamedButton): string = controller.nameOf(button)
  func both(one, other: NamedButton): string = one.name & ", " & other.name
  @[(tr"Directions", tr"Go from button to button"),
    (tr"Left stick", tr"Move the pointer"),
    (lowerButton.name, tr"Press what is selected"),
    (tr("{button} and a direction", button = lowerButton.name),
        tr"Drag a player or a shirt number"),
    (leftHandButton.name, tr"Right click. On a button with arrows: go back"),
    (upperButton.name, tr"Done. On the main menus: what is selected"),
    (rightHandButton.name, tr"Go back"),
    (startButton.name, tr"Go back to the main menu"),
    (both(leftShoulder, rightShoulder), tr"Turn the pages"),
    (both(leftTrigger, rightTrigger), tr"Go to the top or the bottom of a list"),
    (selectButton.name, tr"Change the speed of a match"),
    (tr("{select} and {start}", select = selectButton.name, start = startButton.name),
     tr"Quit to the first menu"),
    (tr"Up, down in a text", tr"Change the letter"),
    (tr"Right, left in a text", tr"Add a letter, or delete one")]

func describe(help: InputHelp): string =
  ## What is good to know beside the table.
  case help.device
  of mouseDevice: tr"You can also play with the keyboard or a controller alone."
  of keyboardDevice: tr("Pictures are saved in {folder}", folder = help.pictureFolder)
  of controllerDevice:
    if help.controller.kind != otherController: ""
    else: tr"Select is the small button left of the middle, and Start the one right of it."

func describeSwap(controller: ControllerLayout): string =
  ## What the button says that swaps those of a controller.
  let buttons = case controller.kind
    of xboxController, nintendoController, steamController: tr"Swap A/B and X/Y"
    of playStationController: tr"Swap Cross/Circle and Square/Triangle"
    of otherController: tr"Swap lower/right and left/upper"
  buttons & ": " & (if controller.isSwapped: tr("On", context = "an option")
                    else: tr("Off", context = "an option"))

func inputHelpPage*(lettering: Lettering; title: string; sections: Sections;
                    help: InputHelp): Page =
  ## What the player can do with one device, on a page that also has other sections. The target of
  ## the button for each device is its place.
  result = newPage(lettering)
  result.addTitle(title)
  let device = ord(help.device)
  result.addTabs(devicesBar, [(ord(mouseDevice), @[tr"Mouse"]),
                              (ord(keyboardDevice), @[tr"Keyboard"]),
                              (ord(controllerDevice), @[tr"Controller"])], device)
  result.addSections(sections,
                     previousPage = if device > 0: some(device - 1) else: none(int),
                     nextPage = if device < ord(high(InputDevice)): some(device + 1)
                                else: none(int))
  if help.device == controllerDevice:
    result.addButton(swapArea, [help.controller.describeSwap], some(swapTarget),
                     style(tiny, silver), box(darkBlue))
  let rows = case help.device
             of mouseDevice: listMouseRows()
             of keyboardDevice: listKeyboardRows(help.isMac)
             of controllerDevice: listControllerRows(help.controller)
  let places = tableArea.rows(mostRows)
  result.addShade(area(tableArea.x, tableArea.y, tableArea.width, rows.len * places[0].height))
  for i, row in rows:
    let cells = area(places[i].x + rowMargin, places[i].y, places[i].width - 2 * rowMargin,
                     places[i].height).columns(tableWeights)
    result.writeLeft(cells[0], row.input, style(medium, softYellow))
    result.writeLeft(cells[1], row.result, style(medium, silver))
  result.writeCentered(noteArea, [help.describe], style(small, white))
  result.addDone
