## What the computer's clubs say to bids, and who is told, on the port's pages and the original's.

import std/[algorithm, options]
import host/[computer, deals_bridge, live_deals, live_game, processor]
import original_saves/[addresses, original_memory, random_reader]
import sim/[deals, games, named_values, worth]
import ui/[bars, call_up, letters, player]
import pairs, person_story, player, suites, walks

const
  seller = brentford
  isStopped = 0xA44961'u32.listed ## whether the days go by only when the player says so

func judge(memory: OriginalMemory; id: PlayerId): float =
  ## What he is worth to anybody.
  var random = memory.readRandom
  memory.openTrade.estimateWorth(id, freeOnContractEnd, none(ClubId), random)

proc addBids(turn: int): proc (memory: OriginalMemory) =
  ## Let there be a bid for each player of a club, in every way: of a person, or of another club
  ## while a person has the player on the shortlist, or while nobody cares.
  result = proc (memory: OriginalMemory) =
    const shares = [0.05, 0.6, 0.95, 1.4]
    varyPlayers(seller, turn)(memory)
    let squad = memory.readClub(seller)
    let today = memory.readGame.today.get
    var team = memory.readClub(arsenal)
    for i in 0 ..< squad.squadSize:
      let id = squad.squad[i].get
      let buyer = if (i + turn) mod 3 == 0: arsenal else: chelsea
      if i mod 3 == 1 and i div 3 < team.shortlist.len:
        team.shortlist[i div 3] = ShortlistPlace(player: some(id), importance: 1)
      var player = memory.readPlayer(id)
      if i mod 4 == 3: player.contractEnds = some(Date(day: 30, month: 6, year: today.year - 1))
      memory.writePlayer(id, player)
      var bid = openBid(buyer, unlisted.after(i mod 6), today)
      bid.value = float(int(memory.judge(id) * shares[(i + turn) mod shares.len]))
      if i mod 5 == 0:
        bid.exchanges.add Exchange(player: memory.readClub(buyer).squad[i mod 7].get,
                                   worth: 100_000)
      memory.writeDeal(i, Deal(player: id, waits: [2, 3, 4], bids: @[bid]))
    memory.writeClub(arsenal, team)

proc wantForCountry(deal: int): proc (memory: OriginalMemory) =
  ## Let the player of a deal be only on the shortlist of a country that a person leads.
  result = proc (memory: OriginalMemory) =
    addBids(0)(memory)
    let id = memory.readDeals[deal].player
    let country = memory.readPlayer(id).nation.get
    var (club, team) = (memory.readClub(arsenal), memory.readClub(country))
    for place in club.shortlist.mitems: place.player = none(PlayerId)
    team.shortlist[0] = ShortlistPlace(player: some(id), importance: 1)
    memory.writeClub(arsenal, club)
    memory.writeClub(country, team)
    memory.giveCountry(country, club.manager.get)

suite "a bid for a player of the computer's club":
  for turn in 0 .. 5:
    test "is answered as in the original, " & $turn:
      let pair = openMenu(addBids(turn))
      for i, deal in pair.original.computer.memory.readDeals:
        for player in [pair.original, pair.port]: player.computer.memory.write(isStopped, 0'u8)
        pair.walk(answerBidAt, {eax: i, edx: 0, ebx: (i div 2 + turn) mod 3}, 1000 * turn + i)
        check pair.original.computer.memory.read(isStopped, uint8) ==
          pair.port.computer.memory.read(isStopped, uint8)
      pair.compareEverything(pointerScratch)

  test "is told by the name of the country again, if its person takes interest again":
    const (wanted, factfile) = (1, 0)
    let pair = openMenu(wantForCountry(wanted))
    pair.begin(answerBidAt, {eax: wanted, edx: 0, ebx: 0}, "the news")
    for (action, answer) in [(takeOffShortlist, yesTarget), (addToShortlist, doneTarget)]:
      pair.press(factfile, $action & ", the player")
      pair.press(ord(PlayerAction.callUp), $action & ", what can be done")
      for number in [ord(action), answer]: pair.press(number, $action)
      while pair.original.controlNumbers.sorted != @[factfile, doneTarget]:
        pair.press(doneTarget, $action & ", back")
    pair.press(doneTarget, "read")
