## How clubs and people look for players in a world, and the lists of transfers, against the
## original.

import std/[options, os, sequtils, strutils]
import helpers/[dealings, displays, known_runs, menu_days, pairs, player, states, suites,
                world_days]
import host/[addresses, computer, devices, live_game, processor]
import original_saves/original_memory
import play/[doors, whole_game]
import play/menus/main_menu
import play/teams/[opened_pages, team_pages]
import play/transfers/[market_days, transfers]
import sim/transfers/search
import ui/search
import sim/transfers/transfers as lists
import play/days/club_days except Player
import play/days/everybody except Player
import play/transfers/search except Player
import world/worlds except Player
from ui/letters import yesTarget
from ui/page import textStroke
from helpers/walks import arsenal, barcelona

# --- Lists of transfers ---
# The lists of transfers in a world, and the menu that leads to them, against the original's.

const
  laterMonth = seasonFolder / "1997-10" ## with more transfers, and without a manager
  monthsAt = 0x8EA00'u32
  latestAt = 0x8F570'u32
  teamAt = 0x8FC54'u32
  mostListedPages = 3 ## how far to turn, which can be too far
  firstPlayer = 10
  teamStep = 211
  firstRealTeam = 5
  monthCount = 12
  mostCountries = 8 ## as many as the menu has room for
  transferSize = 0x15
  transferCountAt = 0xA3AF26'u32.listed
  extraReputationsAt = 0x58529E'u32.listed ## one byte in each club

proc varyTransfers(memory: OriginalMemory) =
  ## Give every transfer another day, kind and fee than it had, so that every sort is there.
  memory.waitForPlayer
  for i in 0 ..< int(memory.read(transferCountAt, int16)):
    let start = transferListAt + uint32(i * transferSize)
    memory.write(start + 0x1, uint8(1 + 7 * i mod 28))
    memory.write(start + 0xA, uint8(i mod 7))
    memory.write(start + 0x13, uint8(i mod 5 == 0))
    memory.write(start + 0x14, uint8(i mod 3 == 0))
  for i in 0 ..< int(memory.read(clubCountAt, int16)):
    memory.write(extraReputationsAt + uint32(i * clubSize), uint8(i mod 3))

proc turnPages(pages: Pair; previous, next: int; where: string) =
  ## To the last page of a list and further, and back.
  if not pages.port.has(firstPlayer): return
  for i in 1 .. mostListedPages: pages.press(next, where & ", next " & $i)
  for i in 1 .. mostListedPages: pages.press(previous, where & ", previous " & $i)

proc lookAtMenu(menus: MenuDays) =
  ## Each list from the menu, the page of a player, and the buttons that need a manager.
  menus.walk("the menu", transfersAt, showTransferMenu, proc (pages: Pair) =
    for page in TransferPage:
      if not pages.port.has(ord(page)): continue
      pages.press(ord(page), $page)
      if page >= latestTransfers and pages.port.has(firstPlayer):
        pages.press(firstPlayer, $page & ", player")
        pages.press(doneControl, $page & ", player, done")
      pages.press(doneControl, $page & ", done")
    pages.pressLast(doneControl, "leaving"))

proc lookAtMenuSizes(menus: MenuDays) =
  ## The menu with each number of buttons that it can have.
  for count in 1 .. mostCountries:
    menus.days.vary(proc (memory: OriginalMemory) =
      memory.write(playedAt + uint32(count - 1), 1'u8))
    menus.walk("the menu with " & $count & " countries", transfersAt, showTransferMenu,
               proc (pages: Pair) = pages.pressLast(doneControl, "leaving"))

proc lookAtMonths(menus: MenuDays) =
  ## Every list in every month, there and back.
  let (world, display) = (menus.world, menus.days.display)
  for list in MonthlyList:
    let where = $list
    menus.days.comparePage(where, monthsAt, proc () =
      display.showMonths(world.game, world.listTransfers, TransferPage(list),
          keepsWrongYear = true),
      @[(eax, ord(list))], proc (pages: Pair) =
        pages.turnPages(2, 3, where)
        for i in 1 .. monthCount + 1: pages.press(0, where & ", month before " & $i)
        for i in 1 .. monthCount + 2: pages.press(1, where & ", month after " & $i))

proc lookAtLatest(menus: MenuDays) =
  let (world, display) = (menus.world, menus.days.display)
  menus.days.comparePage("the latest", latestAt,
                         proc () = display.showLatestTransfers(world.game, world.transfers), @[],
                         proc (pages: Pair) = pages.turnPages(0, 1, "the latest"))

proc lookAtTeam(menus: MenuDays; team: int) =
  ## Who came to a team, and who left it.
  let (world, display) = (menus.world, menus.days.display)
  let where = "team " & $team
  menus.days.comparePage(where, teamAt, proc () =
    display.showTeamTransfers(world.game, world.listTransfers, ClubId(team), isBySeason = false),
    @[(eax, team)], proc (pages: Pair) =
      pages.turnPages(1, 2, where)
      pages.press(0, where & ", out")
      pages.turnPages(1, 2, where & ", out")
      pages.press(0, where & ", in"))

proc lookAtTeams(menus: MenuDays) =
  ## Arsenal and teams from everywhere.
  menus.lookAtTeam(int(arsenal))
  for team in countup(firstRealTeam, menus.world.game.clubs.len - 1, teamStep):
    menus.lookAtTeam(team)

suite "the transfers of a world":
  comparedTest "are listed as by the original in the first weeks":
    let menus = newMenuDays(matchDay.makePath, waitForPlayer)
    menus.lookAtMenu
    menus.lookAtMenuSizes
    menus.close

  comparedTest "need a person for some of the menu":
    let menus = newMenuDays(unattended.makePath, waitForPlayer)
    menus.lookAtMenu
    menus.close

  comparedTest "have the original's lists of every sort":
    for prepare in [waitForPlayer, varyTransfers]:
      let menus = newMenuDays(matchDay.makePath, prepare)
      menus.lookAtMonths
      menus.lookAtLatest
      menus.lookAtTeams
      menus.close

  comparedTest "are listed as by the original later in the season":
    let menus = newMenuDays(laterMonth, waitForPlayer)
    menus.lookAtMenu
    menus.lookAtMonths
    menus.lookAtTeams
    menus.close

# --- Search walks ---
# Clicking through the search for players and the shortlist, on two pages that are compared.

const
  yes* = 1
  no* = 0
  offMiddle = 15 ## to click on one half of a button
  clicksThroughPages = 3 ## which can be too many
  scoutCount = 5
  limitTargets = 1 .. 76
  shortlistAt = 0x179
  shortlistStep = 5
  shortlistCount = 16
  firstListed = 100 ## a player on the shortlist, and how far apart the others are
  listedStep = 601
  # Offers for players: how many have one, and for each the player, who offers, and how many do.
  bidSize = 0x341
  bidderAt = 7
  bidderCountAt = 0x340

proc waitForPlayer*(memory: OriginalMemory) = memory.write(settingUpAt, 1'u8)

proc addBid(memory: OriginalMemory; player: int) =
  ## Let Arsenal have made an offer for a player.
  let count = memory.read(dealCountAt, int16)
  let start = dealsAt + uint32(count * bidSize)
  memory.write(start, int16(player))
  memory.write(start + bidderAt, int16(arsenal))
  memory.write(start + bidderCountAt, 1'u8)
  memory.write(dealCountAt, count + 1)

proc fillShortlist*(memory: OriginalMemory) =
  ## Put players from everywhere on Arsenal's shortlist, one of them with an offer.
  memory.waitForPlayer
  memory.addBid(firstListed + listedStep)
  for i in 0 ..< shortlistCount:
    memory.write(clubsAt + uint32(int(arsenal) * clubSize + shortlistAt + i * shortlistStep),
                 int16(firstListed + i * listedStep))

func target(question: Question): int = firstQuestionTarget + ord(question)

proc turn(pair: Pair; question: Question; step: int; where: string) =
  ## Click on the right half of a button, or with a step of -1 on the left one.
  pair.act(where & ", " & $question, proc (player: Player) =
    let (x, y) = player.computer.memory.readControl(question.target).middle
    player.click(x + step * offMiddle, y))

proc typeWords(pair: Pair; words: string) =
  pair.act("words " & words, proc (player: Player) = player.typeText(words))

proc turnPages*(pair: Pair; where: string) =
  ## Through the pages of a list, and back.
  for i in 1 .. clicksThroughPages: pair.press(nextTarget, where & ", next " & $i)
  for i in 1 .. clicksThroughPages: pair.press(previousTarget, where & ", previous " & $i)

proc tryAnswers*(pair: Pair; questions: Slice[Question]) =
  ## Each answer to these questions, with what it finds.
  const answerCounts: array[statusQuestion .. orderQuestion, int] = [6, 5, 4, 6, 10, 12, 2, 2, 6]
  for question in questions:
    for i in 1 .. answerCounts[question]:
      let where = $question & " " & $i
      pair.turn(question, 1, where)
      pair.press(searchTarget, where & ", search")
      if question == orderQuestion: pair.turnPages(where)
    pair.turnPages($question)
    pair.turn(question, -1, "back")
    pair.turn(question, 1, "usual again")
  pair.press(resetTarget, "reset")
  pair.press(searchTarget, "search after reset")

proc tryScouts*(pair: Pair) =
  ## Each scout's advice, and another scout in his place, or not.
  for i in 1 .. scoutCount:
    let where = "scout from the last " & $i
    pair.turn(placeQuestion, -1, where)
    pair.press(searchTarget, where & ", search")
    pair.press(appointTarget, where & ", appoint")
    pair.press(yes, where & ", yes")
    pair.press(doneControl, where & ", appointed")
    pair.turnPages(where)
  pair.press(appointTarget, "appoint")
  pair.press(no, "appoint, no")

proc tryWords*(pair: Pair; words: string) =
  ## A search for a text, what follows it, and leaving the page after it.
  pair.turn(wordsQuestion, 1, words)
  pair.typeWords(words)
  pair.turnPages(words)
  pair.turn(ageQuestion, 1, words)
  pair.press(searchTarget, words & ", of an age")
  pair.turn(wordsQuestion, 1, words & ", off")
  pair.press(searchTarget, words & ", without words")
  pair.turn(wordsQuestion, 1, words & ", again")
  pair.typeWords(words)

proc tryWays*(pair: Pair) =
  ## The pages of players, and back.
  for number in [firstPlayerTarget, firstPlayerTarget + playersPerPage - 1]:
    pair.press(number, "opens " & $number)
    pair.press(doneControl, "back from " & $number)

proc tryShortlist*(pair: Pair) =
  ## The shortlist, and to take players off it.
  for number in [firstPlayerTarget, doneControl, removeTarget, removeTarget]:
    pair.press(number, "shortlist " & $number)
  for answer in [yes, no, yes]:
    for number in [removeTarget, firstPlayerTarget + 2, answer]:
      pair.press(number, "removing " & $number)
    if answer == yes: pair.press(doneControl, "removed")
  for number in [removeTarget, searchTarget, removeTarget, skillsTarget, doneControl]:
    pair.press(number, "removing and " & $number)
  pair.press(resetTarget, "shortlist, reset")
  pair.press(searchTarget, "shortlist, search")

proc trySkills*(pair: Pair) =
  ## The page of the limits, and what is found within them. The search is remembered for later.
  pair.press(skillsTarget, "skills")
  for number in limitTargets: pair.press(number, "limit " & $number)
  for (number, count) in [(2, 8), (1, 1), (44, 12), (43, 1), (42, 20), (41, 22), (31, 5), (59, 9)]:
    for i in 1 .. count: pair.press(number, "limit " & $number & ", " & $i)
  pair.press(doneControl, "skills, done")
  pair.press(searchTarget, "search within limits")
  pair.turnPages("within limits")
  pair.turn(positionQuestion, 1, "within limits")

proc trySkillsAgain*(pair: Pair) =
  ## What was looked for last, when the page is opened once more.
  pair.press(resetTarget, "remembered, reset")
  pair.press(searchTarget, "remembered, search")
  for number in [skillsTarget, 2, 0, doneControl]: pair.press(number, "skills again " & $number)

proc tryPlaces*(pair: Pair; who: string) =
  ## Look in each place.
  pair.turnPages(who)
  for place in WantedPlace:
    pair.turn(placeQuestion, 1, who & " " & $place)
    pair.press(searchTarget, who & ", search " & $place)
  pair.press(resetTarget, who & ", reset")

# --- Deals ---
# Clubs that look for players, and talks about players, in a world and in the original.

const
  daysPerTurn = 5
  realDays = 4 .. 8

proc countDay(days: WorldDays) =
  ## Another day has gone by since the game began.
  let count = days.world.game.daysPlayed + 1
  days.world.game.daysPlayed = count
  if not isAlone(): days.hosted.memory.write(daysPlayedAt, int16(count))

proc letClubsShop(dealing: Dealing; day: int) =
  let (days, people, computer) = (dealing.days, dealing.people, dealing.days.hosted)
  days.countDay
  days.doStep("day " & $day & ", shopping", seed = some(day),
    hosted = proc () = discard computer.call(goShoppingAt, noRegisters),
    own = proc () =
      people.tellDeadlines
      people.letClubsShop)

proc passDays(dealing: Dealing; days: Slice[int]; where: string) =
  ## Let the clubs look for players and all talks go on.
  for day in days:
    dealing.days.goTo(day)
    dealing.letClubsShop(day)
    dealing.goOnWithTalks(day)
  dealing.finish(where)

proc compareTalks(prepare: proc (memory: OriginalMemory); seed: int) =
  ## A day on which only what was agreed on goes on.
  let dealing = newDealing(prepare)
  dealing.goOnWithTalks(seed)
  dealing.finish("turn " & $seed)

proc askAboutFree(kept: set[Bug]): string =
  ## What a manager is told about a player who comes from Barcelona without a fee.
  let world = readWorld(agreeOnTransfer("Ciric", barcelona, 0, isForced = true))
  let reader = newReader([yesTarget, doneControl])
  world.newPeople(reader, kept).letTalksGoOn
  result = ""
  for page in reader.seen:
    result.add page.strokes.filterIt(it.kind == textStroke).mapIt(it.text).join(" ")

suite "the talks of a world":
  comparedTest "are those of the original with all kinds of deals":
    for seed in 0 .. 13:
      let dealing = newDealing(openMarket(seed, 25))
      for day in 1 .. daysPerTurn:
        dealing.days.goTo(20 + (seed + day) mod 7)
        dealing.goOnWithTalks(100 * seed + day)
      dealing.finish("seed " & $seed)

  comparedTest "are those of the original while clubs look for more players":
    for seed in 0 .. 2: newDealing(openMarket(seed, 25)).passDays(21 .. 23, "seed " & $seed)

  comparedTest "are those of the original when a club has spent its money":
    newDealing(spendMoney).passDays(21 .. 21, "the money")

  comparedTest "have to end when the last day has come for one of the clubs":
    for turn, club in [arsenal, barcelona]: compareTalks(openLastDay(club, turn), turn)

  comparedTest "depend on what the boards think of the price":
    for turn in 0 .. 5: compareTalks(openPricey(turn), turn)

  comparedTest "let a club pay with players when it raises its bid":
    for turn in 0 .. 2: compareTalks(openSwaps(turn), turn)

  comparedTest "end with the club that the player likes most":
    for turn in 0 .. 2: compareTalks(openContest(turn), turn)

  comparedTest "let a manager look at a player before the last word":
    const (yes, factfile) = (1, 2)
    let dealing = newDealing(agreeOnTransfer("Hanmer", otherClub, 500_000))
    dealing.goOnWithTalks("the question", proc (pages: Pair) =
      for control in [factfile, doneControl, yes, doneControl]:
        pages.press(control, "control " & $control))
    dealing.finish("the transfer")

  comparedTest "end with somebody who moves by the rules of the Bosman case":
    compareTalks(agreeOnTransfer("Ciric", barcelona, 0, isForced = true), seed = 1)

  test "say who that is, which the original left out":
    check "agreed" notin {cutBosmanNews}.askAboutFree
    check "agreed" in {}.askAboutFree

  for month in ["1997-08", "1997-11", "1998-03", "1998-06"]:
    comparedTest "go on in a real season, " & month:
      let path = seasonFolder / month
      if not fileExists(path): skip()
      else:
        newDealing(proc (memory: OriginalMemory) =
          memory.waitForPlayer
          if month == "1998-03": memory.letLastDayCome, path).passDays(realDays, month)

  comparedTest "go on elsewhere when nobody plays":
    newDealing(path = stateFolder / "seasons" / "france-italy-spain" / "1997-08").passDays(
      realDays, "elsewhere")

# --- The search for players ---
# The search for players and the shortlists of a world, against those in the original. The page
# of a club is left out, as the original takes new random numbers from the clock for it.

const
  showSearchAt = 0x903C0'u32 ## of the team in `eax`; with 1 in `edx`, its shortlist
  monthsLater = seasonFolder / "1998-03"

proc varyPlayers(memory: OriginalMemory) =
  ## Let some have no price, whose worth then depends on who asks, and let some be for loan.
  memory.waitForPlayer
  for number in 0 ..< memory.countPlayers:
    let id = PlayerId(number)
    var player = memory.readPlayer(id)
    if number mod 3 == 0: player.askingPrice = 0
    if number mod 4 == 1: player.transferStatus = forLoan
    memory.writePlayer(id, player)

type Looking = object
  ## Somebody who looks for players in both games.
  days: WorldDays
  doors: Doors

proc newLooking(path: string; prepare: proc (memory: OriginalMemory) = waitForPlayer): Looking =
  let days = newWorldDays(path, prepare)
  let (doors, people) = (newDoors(), newPeople(days.world, days.display, allBugs))
  doors.connect(people)
  let teamPages = days.world.newTeamPages(days.display, doors, allBugs)
  doors.openSquad = proc (team: ClubId) = teamPages.showTeam(team)
  doors.openPlayer = proc (player: PlayerId) = teamPages.showPlayer(player)
  days.openBy(doors)
  Looking(days: days, doors: doors)

proc look(looking: Looking; where: string; walk: proc (pages: Pair); team = int(arsenal);
          isShortlist = false) =
  ## Open the page of a team, go through it and leave it.
  looking.days.comparePage(where, showSearchAt,
                           proc () = looking.doors.openSearch(ClubId(team), isShortlist),
                           @[(eax, team), (edx, ord(isShortlist))], walk)

suite "the search for players of a world":
  comparedTest "finds the same players for each answer":
    let looking = newLooking(matchDay.makePath, varyPlayers)
    looking.look("answers", proc (pages: Pair) = pages.tryAnswers(statusQuestion .. orderQuestion))
    looking.days.close

  comparedTest "finds the same by words, scouts and skills, and knows the last search":
    let looking = newLooking(matchDay.makePath)
    for words in ["ar", "A.SH", "adams t", "wright,i", "ian wr"]:
      looking.look("words", proc (pages: Pair) = pages.tryWords(words))
    looking.look("scouts", tryScouts)
    looking.look("ways", tryWays)
    looking.look("skills", trySkills)
    looking.look("skills again", trySkillsAgain)
    looking.days.close

  comparedTest "is the same for a national team and for the shortlist":
    let looking = newLooking(matchDay.makePath, fillShortlist)
    let england = looking.days.world.game.specialNations[theEnglish].get
    looking.look("England", proc (pages: Pair) = pages.tryPlaces("England"), team = int(england))
    looking.look("shortlist", tryShortlist, isShortlist = true)
    looking.days.close

  comparedTest "is the same later in the season":
    for month in [laterMonth, monthsLater]:
      if not fileExists(month): skip()
      else:
        let looking = newLooking(month)
        looking.look("later", proc (pages: Pair) = pages.tryAnswers(placeQuestion .. orderQuestion))
        looking.days.close
