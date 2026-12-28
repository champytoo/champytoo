## The transfer market of the computer's clubs, against the original's.

import std/[options, os, strutils]
import host/[computer, fraction_calls, live_random, market_bridge, original, processor]
import io/[layouts, records, texts]
import original_saves/[addresses, game_reader, original_memory]
import sim/[amounts, complaints, joining, market, random, scouts, selling, teams, wages, worth]
import ui/report_texts
import pairs, player, states, suites

const
  (worthAt, wageAt, wageLimitAt) = (0x8B8D8'u32, 0x8C1A8'u32, 0x8C6B4'u32)
  (refusalAt, reluctanceAt) = (0x80344'u32, 0x80EB0'u32)
  (complaintAt, adviceAt) = (0x8143C'u32, 0x93144'u32)
  complaintTextAt = 0x8BF5B0'u32.listed
  (contractAt, acceptanceAt) = (0x8CD74'u32, 0x8E8EC'u32)
  demandAt = 0xA41EA0'u32.listed
  demandSize = 0x1B
  (mostPart, wholePart) = (130, 100.0) ## of the wage that he wants
  firstYear = 1900
  anyClub = -1
  firstRefusal = 2
  quietAnswer = 0xFF ## when a player does not complain, but is less happy
  months = ["1997-08", "1998-01", "1998-06"] ## as recorded by `season`
  playerStep = 3
  (playedStep, otherStep, planCount) = (5, 200, 3)
  clubsAt = 0x585260'u32.listed
  clubSize = 0x5BA
  randomAt = 0xF6ED8'u32.listed
  clubStep = 89

type Asking = object
  ## A player and a club, and both ways to ask about them.
  computer: Computer
  live: LiveMarket
  player: PlayerId
  club: ClubId
  before: Random ## the generator, before anybody is asked

proc expect[T](asking: Asking; what: string; found, expected: T) =
  if found != expected:
    raise newException(Mismatch, "$1 of player $2 for club $3: $4, not $5".format(
      what, asking.player, asking.club, found, expected))

template compare(asking: Asking; what: string; original, rule: untyped) =
  ## Compare what a rule says and draws with what the original does. The rule finds its generator in
  ## `random`.
  block:
    asking.computer.memory.writeRandom(asking.before)
    let expected = original
    var random {.inject.} = asking.before
    template market: untyped {.inject, used.} = asking.live.market
    asking.expect(what, rule, expected)
    asking.expect(what & ": random numbers", random, asking.computer.memory.readRandom)

proc ask(asking: Asking; listing: Address; registers: openArray[(Register, int)];
         stack: varargs[int]): int =
  ## Call a routine of the original that answers with a byte.
  asking.computer.call(listing, registers, stack) and 0xFF

func toNumber[T: enum](answer: Option[T]; first = 1): int =
  ## How the original counts the answers of a rule that mostly has nothing to say.
  if answer.isSome: ord(answer.get) + first else: 0

proc compareMoney(asking: Asking) =
  ## What a player is worth, wants and gets.
  let (id, club) = (asking.player, asking.club)
  for kind in WorthOf:
    for buyer in [none(ClubId), some(club)]:
      asking.compare($kind,
                     asking.computer.callForFraction(worthAt, {eax: int(id), edx: ord(kind),
                       ebx: (if buyer.isSome: int(buyer.get) else: anyClub)}),
                     market.estimateWorth(id, kind, buyer, random))
  asking.compare("the wage",
                 asking.computer.callForFraction(wageAt, {eax: int(id), edx: int(club)}),
                 market.demandWage(id, club))
  for payer in [club, asking.live.market.player(id).club.get]:
    if asking.live.market[payer].country.isSome:
      asking.compare("the highest wage",
                     asking.computer.callForFraction(wageLimitAt, {eax: int(payer), edx: int(id)}),
                     market.limitWage(id, payer, random))

proc readDemand(computer: Computer): Contract =
  ## The contract that the original has worked out last.
  openRecord(computer.memory.place(demandAt, demandSize), demandSize, isWriting = false).exchange(
    result)

proc compareContracts(asking: Asking) =
  ## What contract he wants, and whether he would sign for a little less.
  let (id, club) = (asking.player, asking.club)
  for outlook in Outlook:
    asking.computer.call(contractAt, {eax: int(id), edx: int(club), ebx: ord(outlook) + 1, ecx: 0})
    let wanted = asking.computer.readDemand
    asking.compare("the contract", (wanted.wage, wanted.ends, wanted.bonuses, wanted.clauses),
                   (let wish = market.demandContract(id, club, outlook);
                    (wish.wage, wish.ends, wish.bonuses, wish.clauses)))
    var offer = wanted
    offer.wage = wanted.wage * float(int(id) mod mostPart) / wholePart
    inc offer.ends.get.year, int(id) mod 3 - 1
    let wage = cast[array[2, int32]](offer.wage)
    asking.compare("the answer to an offer",
                   asking.ask(acceptanceAt, {eax: int(id), edx: int(club)}, int(wage[0]),
                              int(wage[1]), offer.ends.get.year - firstYear, ord(outlook) + 1),
                   ord(market.acceptsContract(id, club, offer, outlook)))

proc compareMinds(asking: Asking) =
  ## Whether a club lets a player go, and whether he wants to.
  let (id, club) = (asking.player, asking.club)
  let owner = asking.live.market.player(id).club.get
  for isLoan in [false, true]:
    asking.compare("the refusal, loan " & $isLoan,
                   asking.ask(refusalAt, {eax: int(owner), edx: int(id), ebx: int(club),
                                          ecx: ord(isLoan)}, 0, 0),
                   market.findRefusal(Enquiry(player: id, buyer: club, isLoan: isLoan),
                                      random).toNumber(firstRefusal))
    for (isDesperate, countsSettled) in [(false, false), (true, false), (false, true)]:
      asking.compare("the reluctance, loan $1, desperate $2, settled $3".format(
                       isLoan, isDesperate, countsSettled),
                     asking.ask(reluctanceAt, {eax: int(id), edx: int(club), ebx: 0,
                                               ecx: ord(isLoan)}, ord(isDesperate),
                                ord(countsSettled)),
                     market.findReluctance(Invitation(player: id, buyer: club, isLoan: isLoan,
                       isDesperate: isDesperate, countsSettled: countsSettled)).toNumber)
  for scout in 0 ..< scoutCount:
    asking.compare("the advice of scout " & $scout,
                   asking.ask(adviceAt, {eax: int(club), edx: scout, ebx: int(id)}),
                   market.askScout(club, scout, id).toNumber)

func countComplaint(complaint: Option[Complaint]): int =
  ## How the original counts them.
  if complaint.isNone: return 0
  case complaint.get
  of wantsOtherClub, wantsBiggerClub: 1
  of wantsToPlay: 2
  of wantsContract: 3
  of dislikesPrice: 4

func findSome(market: var Market; id: PlayerId; withQuiet: bool; random: var Random):
              Option[Complaint] =
  if withQuiet: market.findGrief(id, random) else: market.findComplaint(id, random)

proc compareComplaint(asking: Asking) =
  ## What he complains about. It can make him less happy. Of every other player, also what he keeps
  ## quiet about.
  const aboutPrice = 4
  let id = asking.player
  let withQuiet = int(id) mod (2 * playerStep) == 0
  if not asking.live.market[asking.live.market.player(id).club.get].isReal: return
  var complaint: Option[Complaint]
  func count(answer: int): int =
    if answer != quietAnswer: answer elif withQuiet: aboutPrice else: 0
  asking.compare("the complaint", asking.ask(complaintAt, {eax: int(id), edx: 0}).count,
                 (complaint = market.findSome(id, withQuiet, random); complaint.countComplaint))
  if complaint.isSome:
    asking.expect("the words of it",
                  asking.live.market.player(id).summarizeComplaint(complaint.get),
                  asking.computer.memory.readText(complaintTextAt).decode)
  asking.expect("the morale", asking.live.market.player(id).morale,
                asking.computer.memory.readPlayer(id).morale)

proc compareRules(computer: Computer) =
  let live = computer.openLiveMarket
  let clubs = live.market.game.clubs.len
  for number in countup(0, live.market.game.players.len - 1, playerStep):
    let club = ClubId(number * clubStep mod clubs)
    if not live.market[club].isReal or live.market.club(club).isNational: continue
    let asking = Asking(computer: computer, live: live, player: PlayerId(number), club: club,
                        before: Random(state: uint32(number)))
    asking.compareMoney
    asking.compareContracts
    asking.compareMinds
    asking.compareComplaint

proc checkRules(snapshot: string) =
  let player = restoreFrom(snapshot, originalOnly)
  let computer = player.computer
  player.perform(proc () = computer.compareRules)
  player.original.close

proc planAll(computer: Computer): seq[Note] =
  ## Let many clubs think about their squads, and the stand-in for no club at all, which the
  ## original asks too.
  let market = computer.openLiveMarket.market
  result = @[]
  for number in 0 ..< market.game.clubs.len:
    let club = ClubId(number)
    if market.club(club).isNational or
        not market[club].isReal and some(club) != market.game.freeTransfer:
      continue
    if number mod (if market[club].isPlayed: playedStep else: otherStep) != 0: continue
    computer.call(planSquadAt, {eax: number, edx: number div playedStep mod planCount})
    result.add Note(what: "club " & $number, result: computer.memory.readBytes(
      clubsAt + uint32(number * clubSize), clubSize) & computer.memory.readBytes(randomAt, 4))

proc checkPlans(snapshot: string) =
  let pair = newPair(snapshot)
  pair.doBoth(planAll)
  pair.compareEverything

suite "the transfer market":
  test "rounds after each step, as a PC does":
    # A Mac can add a product in one step with the multiplication, which gives another last digit.
    # That has made prices differ by 1000 pounds.
    const portugal = 2.1
    check 15.interpolate(worthOfLevel, portugal) == 27.380952380952387
    check 17.interpolate(worthOfLevel, portugal) == 30.71428571428571

  test "takes an amount a last digit below a round one for that":
    check roundDown(499_999.99999999994) == 500_000
    check roundDown(499_999.9) == 475_000
  for month in months:
    let path = stateFolder / "season" / month
    test "plans the squads of clubs as in the original in " & month:
      if fileExists(path): checkPlans(path) else: skip()
    test "follows the original's rules in " & month:
      if fileExists(path): checkRules(path) else: skip()
