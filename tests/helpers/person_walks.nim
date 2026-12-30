## Somebody who plays the hosted game and a world at once, and clicks at random what there is.

import std/[options, random, sequtils, strutils, tables]
import own_games, pairs, player, world_days
import ../host/[computer, devices, page_display]
import sim/[lists, teams]
import sim/teams/squads
import sim/transfers/player_choices
import ui/[bids, contract, fixtures, match_report, menus, messages, page_parts, squad, tactics,
           team_choice]
import world/guests
import sim/matches/contests except Player
import world/worlds except Player
import ui/player as player_page
from sim/football_year import DayStep, matchesArePlayed

# --- Errands ---
# What somebody wants who opens the main menu, and which clicks bring them nearer to it. All else
# on the way is left to chance.

type
  Errand* = enum
    ## What it is about.
    wander ## nothing, but to look around
    explore ## to click what has been clicked least so far
    seeOwn ## a player of their own: to sell or lend him, or to give him a contract
    getOther ## a player of somebody else
    outbid ## the same, for one whom another person wants already
    renewContract
    lendOwn
    borrowOther
    exchangePlayers ## for one of somebody else
    arrangeFriendly
    findPlayer ## the search
    changeTeams ## tactics
    changeJobs ## giving up a team, or asking for another one
    takeHoliday
    joinGame
  PageKind* = enum
    menuPage, managersPage, teamsPage, squadPage, playerPage, offerPage, contractPage, questionPage,
    fixturesPage, exchangePage, approachPage, optionsPage, otherPage
  Situation* = object
    ## What somebody sees who has to click.
    choices*: seq[int] ## the numbers of all that can be clicked
    lastClick*: int
    isForFriendly*: bool ## a team that is chosen now is to play a friendly match

const
  question = @[noTarget, yesTarget]
  aboutOwn = {seeOwn, renewContract, lendOwn}
  dealing = aboutOwn + {getOther, outbid, borrowOther, exchangePlayers}
  hosting = @[ord(homeButton), ord(awayButton)]
  frontMenu* = MainItem.mapIt(ord(it))
  managersMenu = ManagersItem.mapIt(ord(it))

func contains(choices: seq[int]; numbers: seq[int]): bool = numbers.allIt(it in choices)

func isFixturesPage(choices: seq[int]): bool =
  const originalPrint = 0
  const always = @[originalPrint, ord(playedDaysButton), ord(wholeSeasonButton),
                   ord(previousScreen), ord(nextScreen)]
  choices != frontMenu and choices.contains(always) and 8 notin choices and
    firstKindTarget notin choices

func recognize*(choices: seq[int]): PageKind =
  ## Which page has these buttons?
  let others = choices.filterIt(it != doneTarget)
  if choices == frontMenu: menuPage
  elif choices == question: questionPage
  elif others == managersMenu: managersPage
  elif choices.isFixturesPage: fixturesPage
  elif squad.shirtTarget in choices or squad.nameTarget in choices and 0 notin choices: squadPage
  elif firstKindTarget in choices: teamsPage
  elif choices.contains(@[acceptTarget, refuseTarget]) and makeOfferTarget notin choices:
    approachPage
  elif offerTarget in choices and firstPartTarget in choices: contractPage
  elif makeOfferTarget in choices and ord(contractTopic) notin choices: offerPage
  elif choices.contains(PlayerTopic.mapIt(ord(it))) and 10 notin choices: playerPage
  elif others.len > 0 and others.allIt(it <= ord(sendToReserves)): optionsPage
  elif others.contains(@[exchangeTarget, firstExchangeTarget]): exchangePage
  else: otherPage

func inRange(choices: seq[int]; first, last: int): seq[int] =
  choices.filterIt(it in first .. last)

func leadOnMenu(errand: Errand): seq[int] =
  case errand
  of wander, explore: @[]
  of aboutOwn, getOther, outbid, borrowOther, exchangePlayers, arrangeFriendly, changeTeams:
    @[ord(squadsItem)]
  of findPlayer: @[ord(transfersItem)]
  of changeJobs, takeHoliday, joinGame: @[ord(managersItem)]

func leadOnManagers(errand: Errand): seq[int] =
  case errand
  of changeJobs: @[ord(jobNewsItem), ord(resignItem)]
  of takeHoliday: @[ord(holidayItem)]
  of joinGame: @[ord(addItem)]
  of wander, explore, findPlayer, changeTeams, dealing, arrangeFriendly: @[]

func leadOnTeams(errand: Errand; situation: Situation): seq[int] =
  template choices: untyped = situation.choices
  const withTeams = aboutOwn + {changeTeams, arrangeFriendly, takeHoliday}
  if situation.isForFriendly or errand notin withTeams: @[]
  elif choices.len == inRange(choices, firstPageTarget, doneTarget).len: @[firstKindTarget]
  else: choices.inRange(0, 2) # those of people come first

func leadOnSquad(errand: Errand; choices: seq[int]): seq[int] =
  if errand in dealing: choices.inRange(squad.nameTarget, squad.shirtTarget - 1)
  elif errand == changeTeams: @[ord(tacticsButton)]
  elif errand == arrangeFriendly: @[ord(fixturesButton)]
  else: @[]

func leadOnOptions(errand: Errand): seq[int] =
  ## What to do about a player. The same numbers mean something else for one of another club.
  case errand
  of renewContract: @[ord(offerContract)]
  of lendOwn: @[ord(listForLoan)]
  of borrowOther: @[ord(approachForLoan)]
  of exchangePlayers, outbid: @[ord(approachToBuy)]
  of wander, explore, seeOwn, getOther, arrangeFriendly, findPlayer, changeTeams, changeJobs,
      takeHoliday, joinGame: @[]

func leadOnFixtures(errand: Errand; choices: seq[int]): seq[int] =
  if errand != arrangeFriendly: return
  let offered = choices.inRange(ord(offeredMatch), ord(offeredMatch) + daysPerPage - 1)
  if offered.len > 0: offered
  elif ord(homeButton) in choices: hosting & ord(nextScreen)
  else: @[ord(wholeSeasonButton)]

func leadOnExchange(situation: Situation): seq[int] =
  ## Before somebody can be chosen the button for it has to be on. Otherwise his page opens.
  if situation.lastClick == exchangeTarget:
    situation.choices.filterIt(it notin [doneTarget, exchangeTarget])
  else: @[exchangeTarget]

func leadOn*(errand: Errand; situation: Situation): seq[int] =
  ## The buttons that are good for an errand, or none if all are.
  template choices: untyped = situation.choices
  if errand == explore: return @[]
  let good = case choices.recognize
    of menuPage: errand.leadOnMenu
    of managersPage: errand.leadOnManagers
    of teamsPage: errand.leadOnTeams(situation)
    of squadPage: errand.leadOnSquad(choices)
    of playerPage:
      if errand in dealing + {findPlayer}: choices.inRange(ord(manage), ord(callUp)) else: @[]
    of offerPage:
      if errand == exchangePlayers: @[exchangeTarget, makeOfferTarget] else: @[makeOfferTarget]
    of exchangePage: situation.leadOnExchange
    of approachPage: @[acceptTarget, acceptTarget, exchangeTarget]
    of contractPage: @[offerTarget]
    of questionPage: @[yesTarget]
    of fixturesPage: errand.leadOnFixtures(choices)
    of optionsPage: errand.leadOnOptions
    of otherPage: @[]
  good.filterIt(it in choices)

# --- Match leaders ---
# Somebody who leads teams through their matches in the hosted game and in a world at once: names
# the teams, looks at the reports, changes players, and answers all questions.

type
  Sight* = enum
    ## What can be met on the way.
    teamNamed, teamRefused, questionAsked, matchStopped, playerReplaced, tacticsSeen, reportSeen
  Leader* = ref object
    days: WorldDays
    luck: Rand
    refusals: int ## of the team that is named now
    seen*: set[Sight]

const
  mostSteps = 3000
  careless = 2 ## so often a team is named without a look at who can play
  (yesControl, noControl) = (1, 0)
  pitchSide = (320, 240)
  corner = (x: 638, y: 478) ## where nothing can be clicked
  firstSubstitute = lineupSize ## in a list that begins with 0
  mostOnPitch = 3 ## that one visit to the tactics page brings on
  speedUp = uint16(' ')

proc newLeader*(days: WorldDays; seed: int): Leader = Leader(days: days, luck: initRand(seed))

proc isOneIn(leader: Leader; count: int): bool = leader.luck.rand(count - 1) == 0

proc findTeam(leader: Leader; pages: Pair): ClubId =
  ## Whose page is open: that of the first player in the list.
  let world = leader.days.world
  let first = pages.readPlayer(squad.nameTarget)
  for team in world.current.match.teams:
    if first in world.game.clubs[team.club.get].squadPlayers.toSeq: return team.club.get
  raise newException(Mismatch, "a page of a team that does not play")

func putGoalkeeperFirst(world: World; chosen: var seq[PlayerId]) =
  ## Or there would be more goals than the original can count.
  for i, id in chosen:
    let isGoalkeeper = if world.isGuest(id): world.findGuest(id).player.isGoalkeeper
                       else: world.game.players[id].isGoalkeeper
    if isGoalkeeper:
      swap(chosen[0], chosen[i])
      return

proc choose(leader: Leader; team: ClubId): seq[PlayerId] =
  ## Whom to name. At first there may be some who cannot play.
  let world = leader.days.world
  result = if leader.refusals < careless: world.game.clubs[team].squadPlayers.toSeq
           else: world.listAble(team)
  leader.luck.shuffle(result)
  world.putGoalkeeperFirst(result)
  result.setLen(min(result.len, shirtCount))

proc nameTeam(leader: Leader; pages: Pair; where: string) =
  ## Give each shirt to somebody, and take away those that are left.
  let team = leader.findTeam(pages)
  let chosen = leader.choose(team)
  template club: untyped = leader.days.world.game.clubs[team]
  let members = club.squadPlayers.toSeq
  for shirt, member in chosen:
    if not pages.original.has(squad.shirtTarget + shirt): break
    pages.act(where & ", shirt " & $(shirt + 1), proc (player: player.Player) =
      player.drag(squad.shirtTarget + shirt, squad.shirtBoxTarget + members.find(member)))
  for place, member in members:
    if member in chosen or club.findShirt(member).isNone: continue
    pages.act(where & ", no shirt for " & $place, proc (player: player.Player) =
      player.dragTo(squad.shirtBoxTarget + place, corner.x, corner.y))
  leader.seen.incl(if leader.refusals == 0: teamNamed else: teamRefused)
  inc leader.refusals
  pages.press(doneControl, where)

proc bringOn(leader: Leader; pages: Pair; where: string) =
  ## Drag a substitute onto somebody who plays, and perhaps back again.
  let going = leader.luck.rand(lineupSize - 1)
  let coming = firstSubstitute + leader.luck.rand(4)
  if not (pages.original.isDraggable(going) and pages.original.isDraggable(coming)): return
  pages.act(where & ", " & $(coming + 1) & " for " & $(going + 1), proc (player: player.Player) =
    player.drag(tactics.shirtTarget + going, tactics.shirtTarget + coming))
  leader.seen.incl playerReplaced

proc changeTactics(leader: Leader; pages: Pair; where: string) =
  ## On the page of tactics.
  leader.seen.incl tacticsSeen
  for i in 1 .. leader.luck.rand(mostOnPitch):
    if pages.original.has(formationTarget): leader.bringOn(pages, where)
  pages.press(doneControl, where)

proc readReport(leader: Leader; pages: Pair; where: string) =
  ## Look at something in a report, or leave it.
  leader.seen.incl reportSeen
  let views = ReportView.toSeq.mapIt(ord(it)) & tacticsTargets.toSeq
  let next = views.filterIt(pages.original.has(it))
  pages.press(if next.len == 0 or leader.isOneIn(2): doneControl else: leader.luck.sample(next),
              where)

proc watch(leader: Leader; pages: Pair; where: string) =
  ## Let a match go on, faster than usual, and stop it at times.
  if leader.isOneIn(12):
    leader.seen.incl matchStopped
    pages.act(where & ", a stop", proc (player: player.Player) =
      player.click(pitchSide[0], pitchSide[1]))
  else:
    let isFaster = leader.isOneIn(6)
    pages.act(where & (if isFaster: ", at another speed" else: ""), proc (player: player.Player) =
      if isFaster: player.computer.input.pressKey(speedUp)
      player.wait)

proc answer(leader: Leader; pages: Pair; where: string) =
  ## Do the next thing.
  let numbers = pages.original.controlNumbers
  if yesControl notin numbers or numbers.len > 2: discard
  else: leader.refusals = 0 # the match is about to begin, or was refused by the person
  if pages.original.isDraggable(squad.shirtTarget): leader.nameTeam(pages, where)
  elif formationTarget in numbers: leader.changeTactics(pages, where)
  elif doneControl in numbers and numbers.len > 1: leader.readReport(pages, where)
  elif doneControl in numbers: pages.press(doneControl, where)
  elif yesControl in numbers:
    leader.seen.incl questionAsked
    pages.press(if leader.isOneIn(4): noControl else: yesControl, where)
  else: leader.watch(pages, where)

proc lead*(leader: Leader; pages: Pair; where: string) =
  ## Go on until all matches of the day are over.
  var steps = 0
  while pages.original.answer[].isNone:
    inc steps
    if steps > mostSteps: raise newException(Mismatch, where & ": it does not end")
    leader.answer(pages, where & ", step " & $steps)

# --- Person walks ---
# Somebody who plays the hosted game and a world at once, and clicks at random what there is on
# each page, but mostly with some errand in mind: the same in both, from one number.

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
  if walk.errand != Errand.outbid or choice notin squad.nameTarget ..< squad.shirtTarget: return
  let wanted = walk.days.world.listWanted
  if wanted.len > 0: pages.openInstead(choice, walk.luck.sample(wanted))

proc click(walk: PersonWalk; pages: Pair; where: string) =
  if pages.ours.computer.readTyping.isTyping:
    let word = walk.luck.sample(words)
    walk.trail.add '"' & word & '"'
    pages.act(where & ", " & word, proc (player: player.Player) = player.typeText(word))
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
