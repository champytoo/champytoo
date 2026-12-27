## A row for choosing an amount: what it is, and buttons for less, for more, and to begin again.

import std/options
import page

type
  StepperChange* = enum
    ## The buttons, whose numbers follow each other.
    less, more, startAgain
  Stepper* = object
    label*: string
    first*: int ## the number of the first button
    keptPart*: int ## the number under which the background of the amount is remembered
    room*: int ## the weight of the amount's width

const
  textStyle = style(large, silver)

func columns(row: Area; stepper: Stepper): seq[Area] =
  ## The label, `-`, the amount, `+`, `=`, and room that is left over.
  row.columns([9, 1, stepper.room, 1, 1, 11])

func write(page: var Page; area: Area; amount: string) =
  page.writeLeft(area, "  " & amount, textStyle)

func addStepper*(page: var Page; row, labelArea: Area; stepper: Stepper; amount: string) =
  ## The whole row.
  page.writeLeft(labelArea, " " & stepper.label, textStyle)
  let columns = row.columns(stepper)
  func addStep(page: var Page; column: int; text: string; change: StepperChange) =
    page.addButton(columns[column], [text], some(stepper.first + ord(change)),
                   style(medium, softYellow), box(darkBlue))
  page.addStep(1, "-", less)
  page.keep(columns[2], stepper.keptPart)
  page.write(columns[2], amount)
  page.addStep(3, "+", more)
  page.addStep(4, "=", startAgain)

func showAmount*(page: var Page; row: Area; stepper: Stepper; amount: string) =
  ## Write another amount where the old one is.
  let area = row.columns(stepper)[2]
  page.putBack(area, stepper.keptPart)
  page.write(area, amount)

func findChange*(stepper: Stepper; number: int): Option[StepperChange] =
  ## What a button with this number does, if it belongs to the row.
  let place = number - stepper.first
  if place in ord(low(StepperChange)) .. ord(high(StepperChange)): some(StepperChange(place))
  else: none(StepperChange)
