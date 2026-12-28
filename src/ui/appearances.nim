## What the lists of those who play in a match have in common.

import ../sim/matches/matches
import page

const secondCardShift = 2 ## so that a red card after two yellow ones hides neither

func addCards*(page: var Page; appearance: Appearance; area: Area) =
  ## The cards that a player was shown.
  if appearance.yellowCards > 0: page.addBox(area, box(softYellow))
  if appearance.redCard > 0:
    let shift = if appearance.yellowCards == 2: secondCardShift else: 0
    page.addBox(area(area.x + shift, area.y + shift, area.width, area.height), box(brightRed))

func describeStatus(appearance: Appearance): string =
  ## When a player came or went, or nothing.
  case appearance.status
  of onBench, playing: ""
  of cameOn: "on " & $appearance.minuteOn
  of replaced: "sub " & $appearance.minuteOff
  of carriedOff, injured: "inj " & $appearance.minuteOff
  of sentOff: "off " & $appearance.minuteOff

func addStatus*(page: var Page; appearance: Appearance; area: Area) =
  ## When a player came or went, in small letters.
  page.writeCentered(area, [appearance.describeStatus],
                     style(tiny, if appearance.status == cameOn: gold else: paleGray))
