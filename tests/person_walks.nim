## Somebody who plays the hosted game and a world at once, and clicks at random what there is on
## each page, but mostly with some errand in mind: the same in both, from one number.

import std/[options, random, sequtils, strutils, tables]
import host/text_field
import sim/[lists, teams]
import ui/[menus, page_parts]
import errands, lucky_display, match_leaders, pairs, player, world_days
import world/worlds except Player
from sim/football_year import DayStep, matchesArePlayed
from ui/squad import nameTarget, shirtTarget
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
    people*: int ## how many have to be there before the days go on
    wishes*: seq[Errand] ## those that somebody can have
    trail*: seq[string] ## what was done in this step
    tried*: CountTable[string] ## how often each button was clicked, of pages with the same ones
    today: int ## how many days of the game have been played
    holiday*: Slice[int] ## the days on which all are away; none if it ends with day 0
    isForFriendly: bool ## a team that is chosen now would be an opponent
    lastClick: int
    clicks: int ## since the main menu was open, or since the step began

const
  refuseOffer = 5
  mostVisited = 30 ## clicks on one way through the pages, before it leads back
  mostWandered = 14 ## the same without an errand
  mostClicks = 400 ## that a step can take: there can be much news
  words = ["7", "Ada", "250000", "9999999", "Zed"]

proc newPersonWalk*(days: WorldDays; seed, errands: int): PersonWalk =
  PersonWalk(days: days, seed: seed, errands: errands, wishes: Errand.toSeq)

proc beginDay*(walk: PersonWalk; day: int) =
  ## What is clicked depends only on the seed and on the day, so that one can begin with any of
  ## them.
  let seed = walk.seed * 1000 + day
  walk.today = day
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

func isEverybody(walk: PersonWalk; isAway: bool): bool =
  ## Only whoever leads a team can go away or come back.
  template game: untyped = walk.days.world.game
  func isJobless(manager: ManagerId): bool =
    game.managers[manager].club.isNone and game.managers[manager].nationalTeam.isNone
  game.humans.items.allIt(it.isOnHoliday == isAway or it.manager.isJobless)

func hasToJoin(walk: PersonWalk): bool = walk.days.world.game.humans.len < walk.people

func isHolidayTime(walk: PersonWalk): bool = walk.today in walk.holiday

proc followWay(walk: PersonWalk; choices: seq[int]) =
  ## See on which way somebody is: a team that is chosen from the page of matches is an opponent.
  let page = choices.recognize
  if page == fixturesPage: walk.isForFriendly = true
  elif page notin {teamsPage, questionPage}: walk.isForFriendly = false

proc chooseErrand(walk: PersonWalk): Errand =
  ## For a planned holiday all go away together, and later come back together.
  if walk.hasToJoin: return joinGame
  let isPlanned = walk.holiday.b > 0 and walk.today >= walk.holiday.a
  if isPlanned and not walk.isEverybody(isAway = walk.isHolidayTime): takeHoliday
  else: walk.luck.sample(walk.wishes)

func answerHoliday(walk: PersonWalk): Option[int] =
  ## Whether to go away or come back, if that is planned.
  if walk.holiday.b == 0 or walk.days.display.lastTitle != "Manager Holiday": return
  let isLeaving = walk.days.display.lastText.startsWith("Go away")
  let isWanted = walk.today >= walk.holiday.a and isLeaving == walk.isHolidayTime
  some(if isWanted: yesTarget else: noTarget)

func nameOf(choices: seq[int]; choice: int): string =
  ## A button of a page with these.
  let page = choices.recognize
  (if page == otherPage: choices.join(" ") else: $page) & ": " & $choice

proc listNew(walk: PersonWalk; choices: seq[int]): seq[int] =
  ## Those that were clicked least.
  let others = choices.filterIt(it notin [doneTarget, noTarget] or choices.len == 1)
  result = @[]
  var least = int.high
  for choice in others:
    let count = walk.tried.getOrDefault(choices.nameOf(choice))
    if count < least:
      result.setLen(0)
      least = count
    if count == least: result.add choice

proc choose(walk: PersonWalk; choices: seq[int]): int =
  ## What to click next. After many clicks mostly what leads back.
  walk.followWay(choices)
  if choices == @[noTarget, yesTarget] and walk.answerHoliday.isSome: return walk.answerHoliday.get
  if choices == frontMenu:
    walk.clicks = 0
    dec walk.toDo
    walk.errand = walk.chooseErrand
    let isUrgent = walk.hasToJoin or walk.holiday.b > 0 and walk.errand == takeHoliday
    if walk.toDo < 0 and not isUrgent: return ord(goOnItem)
  let most = if walk.errand == wander: mostWandered else: mostVisited
  let isGoingBack = walk.clicks > most and not walk.isOneIn(10)
  let good = walk.errand.leadOn(Situation(choices: choices, lastClick: walk.lastClick,
                                          isForFriendly: walk.isForFriendly))
  if good.len > 0 and not isGoingBack and not walk.isOneIn(3): return walk.luck.sample(good)
  if walk.errand == explore and not isGoingBack and not walk.isOneIn(8):
    let new = walk.listNew(if choices == frontMenu: choices[1 .. ^1] else: choices)
    if new.len > 0: return walk.luck.sample(new)
  if choices == frontMenu: return walk.luck.rand(ord(goOnItem) + 1 .. choices.high)
  if doneTarget in choices and (isGoingBack or walk.isOneIn(4)): return doneTarget
  if isGoingBack and refuseOffer in choices: return refuseOffer
  walk.luck.sample(choices)

func listWanted(world: World): seq[PlayerId] =
  ## Those for whom a person has bid.
  result = @[]
  for deal in world.deals:
    if deal.bids.anyIt(world.game.isLedByHuman(it.club)): result.add deal.player

proc outbid(walk: PersonWalk; pages: Pair; choice: int) =
  ## If any player of a squad is to be opened, open one whom somebody wants.
  if walk.errand != Errand.outbid or choice notin nameTarget ..< shirtTarget: return
  let wanted = walk.days.world.listWanted
  if wanted.len > 0: pages.openInstead(choice, walk.luck.sample(wanted))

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
  walk.tried.inc choices.nameOf(choice)
  walk.lastClick = choice
  if choices.recognize == squadPage: walk.outbid(pages, choice)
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
