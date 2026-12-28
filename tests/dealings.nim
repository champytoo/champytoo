## People who deal with players, on the pages of a world and on the original's.

import std/sequtils
import host/[computer, hosted_world, processor]
import offices/[bid_answers, bid_decision, doors, own_backstage, own_people, own_transfer_office,
                person_doors, team_pages, transfer_office]
import original_saves/[addresses, original_memory]
import known_runs, pairs, player, states, unused_luck, walks, world_days
import sim/[deals, squads]
from sim/bugs import pageBugs

type Dealing* = object
  ## A day on which people deal with players.
  days*: WorldDays
  doors*: Doors
  people*: OwnPeople

const
  decideAboutOwnAt = 0x7D4A4'u32
  decideAboutOtherAt = 0x7C708'u32
  decideAboutBidAt = 0x89200'u32
  answerBidAt = 0x88884'u32
  goOnWithTalksAt = 0x7C590'u32
  dealCountAt = 0xA3AF24'u32.listed
  isStoppedAt = 0xA44961'u32.listed ## whether the days go by only when the player says so
  allMistakes = {low(YearMistake) .. high(YearMistake)}

proc newDealing*(prepare: proc (memory: OriginalMemory) = nil;
                 path = mainMenu.makePath): Dealing =
  let days = newWorldDays(path, prepare)
  if not isAlone(): days.hosted.wasteNoLuck
  let (world, doors) = (days.world, newDoors())
  let people = newPeople(world, days.display, allMistakes)
  doors.connect(people)
  let backstage = world.newBackstage(days.display, doors)
  backstage.overflowsDemands = true
  doors.openPlayer = proc (player: PlayerId) = backstage.showPlayer(player, pageBugs)
  days.openBy(doors)
  Dealing(days: days, doors: doors, people: people)

template game*(dealing: Dealing): untyped = dealing.days.world.game

template deals*(dealing: Dealing): untyped = dealing.days.world.deals

proc readWorld*(prepare: proc (memory: OriginalMemory)): World =
  ## A world on its first day, but for what `prepare` changes.
  let start = restoreFrom(mainMenu.makePath)
  prepare(start.computer.memory)
  result = start.computer.readWorld
  start.close

proc listSquad*(dealing: Dealing; team: ClubId): seq[PlayerId] =
  toSeq(dealing.game.clubs[team].squadPlayers)

proc finish*(dealing: Dealing; where: string) =
  ## Compare the games, and leave both.
  dealing.days.compareWorlds(where)
  dealing.days.close

proc decideAboutOwn*(dealing: Dealing; id: PlayerId; where: string;
                     walk: proc (pages: Pair)) =
  ## Let the manager of a player open the page of what can be done with him.
  let computer = dealing.days.hosted
  dealing.days.walkStep(where, proc () = discard computer.call(decideAboutOwnAt, {eax: int(id)}),
                        proc () = dealing.doors.decideAboutOwn(id), walk)

proc approach*(dealing: Dealing; id: PlayerId; team: ClubId; where: string;
               walk: proc (pages: Pair)) =
  ## Let the manager of a team open the page of what can be done to get a player.
  let computer = dealing.days.hosted
  dealing.days.walkStep(where, proc () =
    discard computer.call(decideAboutOtherAt, {eax: int(id), edx: int(team)}),
    proc () = dealing.doors.decideAboutOther(id, team), walk)

proc forgetDeals*(dealing: Dealing; left: int) =
  ## Let nobody be in talks about too many players.
  dealing.deals.setLen(left)
  if not isAlone(): dealing.days.hosted.memory.write(dealCountAt, int16(left))

proc walkOn*(where: string; seed: int; first = -1): proc (pages: Pair) =
  ## Somebody who clicks here and there, but may know what to click `first`.
  result = proc (pages: Pair) = pages.walkOn(seed, where, first)

proc openOffice(dealing: Dealing): TransferOffice =
  ## Where all clubs are known as they are now.
  result = dealing.people.newTransferOffice
  result.look

proc decideAboutBid*(dealing: Dealing; place: BidPlace; moment: BidMoment; where: string;
                     walk: proc (pages: Pair)) =
  ## Let the manager of a player decide about a bid for him.
  let (computer, display) = (dealing.days.hosted, dealing.days.display)
  dealing.days.walkStep(where, proc () = discard computer.call(decideAboutBidAt, {
    eax: place.deal, edx: place.bid, ebx: ord(moment)}),
    proc () = display.decideAboutBid(dealing.openOffice, place, moment), walk)

proc answerBid*(dealing: Dealing; place: BidPlace; moment: BidMoment; where: string;
                walk: proc (pages: Pair)) =
  ## The same for a club that the computer leads.
  let (computer, display) = (dealing.days.hosted, dealing.days.display)
  dealing.days.walkStep(where, proc () = discard computer.call(answerBidAt, {
    eax: place.deal, edx: place.bid, ebx: ord(moment)}),
    proc () = display.letClubAnswer(dealing.openOffice, place, moment), walk)

proc goOnByThemselves*(dealing: Dealing) =
  ## Let the days go by without a click again.
  dealing.days.world.plan.waitsForPlayer = false
  if not isAlone(): dealing.days.hosted.memory.write(isStoppedAt, 0'u8)

proc compareWaiting*(dealing: Dealing; where: string) =
  ## Do the days wait for a click now, in both or in none?
  let isWaiting = dealing.days.world.plan.waitsForPlayer
  note(ord(isWaiting))
  if isAlone(): return
  if isWaiting != (dealing.days.hosted.memory.read(isStoppedAt, uint8) != 0):
    raise newException(Mismatch, where & ": the days go on only in one of them")

proc goOnWithTalks*(dealing: Dealing; where: string; walk: proc (pages: Pair)) =
  ## Let everybody who takes part in a deal go on with it for a day.
  let (computer, doors) = (dealing.days.hosted, dealing.doors)
  dealing.days.walkStep(where, proc () = discard computer.call(goOnWithTalksAt, noRegisters),
                        proc () = doors.whileDealing: dealing.people.letTalksGoOn, walk)

proc goOnWithTalks*(dealing: Dealing; seed: int) =
  ## The same with somebody who clicks here and there.
  const mostClicks = 400
  let where = "talks " & $seed
  dealing.goOnWithTalks(where, proc (pages: Pair) = pages.walkOn(seed, where, most = mostClicks))
