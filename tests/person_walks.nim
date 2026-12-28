## Somebody who plays the hosted game and a world at once, and clicks at random what there is on
## each page, but mostly with some errand in mind: the same in both, from one number.

import std/[options, random, sequtils]
import host/text_field
from sim/football_year import DayStep, matchesArePlayed
import ui/[bars, main_menu]
import errands, lucky_display, pairs, player, match_leaders, world_days
from ui/letters import noTarget, yesTarget

type
  PersonWalk* = ref object
    days: WorldDays
    seed: int
    luck: Rand
    leader: Leader ## for matches
    errands: int ## most of them that somebody has in the main menu each day
    toDo: int ## still today
    errand: Errand ## the one that is done now
    trail*: seq[string] ## what was done in this step
    clicks: int ## since the main menu was open, or since the step began

const
  refuseOffer = 5
  mostVisited = 30 ## clicks on one way through the pages, before it leads back
  mostWandered = 14 ## the same without an errand
  mostClicks = 400 ## that a step can take: there can be much news
  words = ["7", "Ada", "250000", "9999999", "Zed"]

proc newPersonWalk*(days: WorldDays; seed, errands: int): PersonWalk =
  PersonWalk(days: days, seed: seed, errands: errands)

proc beginDay*(walk: PersonWalk; day: int) =
  ## What is clicked depends only on the seed and on the day, so that one can begin with any of
  ## them.
  let seed = walk.seed * 1000 + day
  walk.luck = initRand(seed)
  walk.leader = walk.days.newLeader(seed)

proc isOneIn(walk: PersonWalk; count: int): bool = walk.luck.rand(count - 1) == 0

proc beginStep*(walk: PersonWalk) =
  walk.clicks = 0
  walk.trail.setLen(0)
  walk.toDo = walk.luck.rand(walk.errands)

proc listChoices(walk: PersonWalk; pages: Pair): seq[int] =
  ## All that can be clicked, but nobody quits the program.
  result = pages.original.controls.filterIt(it.width > 0).mapIt(it.number)
  if walk.days.display.lastTitle == "Quit Game" and result == @[noTarget, yesTarget]:
    result = @[noTarget]

proc choose(walk: PersonWalk; choices: seq[int]): int =
  ## What to click next. After many clicks mostly what leads back.
  if choices == frontMenu:
    walk.clicks = 0
    dec walk.toDo
    if walk.toDo < 0: return ord(goOnItem)
    walk.errand = walk.luck.rand(Errand.low .. Errand.high)
  let most = if walk.errand == wander: mostWandered else: mostVisited
  let isGoingBack = walk.clicks > most and not walk.isOneIn(10)
  let good = walk.errand.leadOn(choices).filterIt(it in choices)
  if good.len > 0 and not isGoingBack and not walk.isOneIn(3): return walk.luck.sample(good)
  if choices == frontMenu: return walk.luck.rand(ord(goOnItem) + 1 .. choices.high)
  if doneTarget in choices and (isGoingBack or walk.isOneIn(4)): return doneTarget
  if isGoingBack and refuseOffer in choices: return refuseOffer
  walk.luck.sample(choices)

proc click(walk: PersonWalk; pages: Pair; where: string) =
  if pages.port.computer.readTyping.isTyping:
    let word = walk.luck.sample(words)
    walk.trail.add '"' & word & '"'
    pages.act(where & ", " & word, proc (player: Player) = player.typeText(word))
    return
  let choices = walk.listChoices(pages)
  if choices.len == 0: raise newException(Mismatch, where & ": nothing can be clicked")
  let choice = walk.choose(choices)
  walk.trail.add $choice
  pages.press(choice, where & " to " & $choice)

proc walkOn*(walk: PersonWalk; pages: Pair; step: DayStep; where: string) =
  ## Go on until the step is over.
  if step == matchesArePlayed:
    walk.leader.lead(pages, where)
    return
  while pages.original.answer[].isNone:
    inc walk.clicks
    if walk.clicks > mostClicks: raise newException(Mismatch, where & ": it does not end")
    walk.click(pages, where & ", click " & $walk.clicks)
