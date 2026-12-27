## Matches arranged by the port's rules: the same day, ground and messages as in the original.

import std/[options, os, random]
import host/[arranging_bridge, computer, guest_memory, layout, live_game, page_display,
    processor, stand_ins]
import sim/[competition_ranks, games, teams]
import days, pairs, states
import player, suites

const
  reasonAt = 0x4F00000'u32 ## where the original has nothing
  reasons = ["", "", "It is raining."]
  shownWishes = 25
  silentWishes = 200
  fewTeams = 5
  crowdSize = 12
  competitions = 0 .. 23 ## those of an English game
  groundOwners = ["Arsenal", "Everton", "England", "Brazil"]
  drawButton = 2
  printAt = 0xBE168'u32
  namedGroundAt = 0x18BB78'u32.listed
  firstYear = 1900
  lastMonth = 6 ## The original has the wrong weekdays for days after the season, which no match
                ## gets in a game. So keep off the last weeks.

type Wish = object
  ## A match for the calendar, as the original is asked for it.
  registers: array[4, int]
  stack: array[7, int]

proc silencePrinting(computer: Computer) =
  ## The original prints the ground that a competition has chosen, where nobody can see it.
  computer.standInFor(printAt, standIn = proc (computer: Computer; registers: Registers): int32 = 0)

proc newPlainPair(snapshot: string): Pair =
  ## Only the arranging is the port's, on top of the original. So nothing else can differ.
  result = Pair(original: restoreFrom(snapshot, originalOnly),
                port: restoreFrom(snapshot, originalOnly), ignoresAnswers: true)
  for player in [result.original, result.port]: player.computer.silencePrinting
  result.port.computer.arrangeMatches(result.port.computer.newHostDisplay)

proc pickTeams(random: var Rand; game: Game; count: int; isNational: bool): seq[ClubId] =
  ## Some real teams of a kind, first the one that a person manages.
  for id in game.clubs.ids:
    if not isNational and game.isLedByHuman(id): result.add id
  while result.len < count:
    let id = ClubId(random.rand(game.clubs.len - 1))
    if game.isReal(id) and game.isNational(id) == isNational and id notin result: result.add id

proc drawWish(random: var Rand; game: Game; teams: array[bool, seq[ClubId]]): Wish =
  ## Any two teams, in any round that is still to come.
  while true:
    let id = CompetitionId(random.rand(competitions))
    template competition: untyped = game.competitions[id]
    let rounds = competition.rounds
    var usable: seq[int]
    for number, round in rounds:
      if round.date.isSome and round.leg != secondLeg and game.today.get < round.date.get and
          round.date.get.month != lastMonth: usable.add number
    if usable.len == 0: continue
    let round = random.sample(usable)
    let some = teams[competition.kind == international]
    let home = random.sample(some)
    let away = random.sample(some)
    if home == away: continue
    let isBackward = competition.kind == league and random.rand(1) == 0
    let date = rounds[round].date.get
    let limit = if isBackward: game.today.get else: Date()
    return Wish(registers: [date.day, date.month, date.year - firstYear, limit.day],
                stack: [limit.month, int(id), round, int(home), int(away),
                        (if isBackward: -1 else: 1), int(reasonAt)])

proc describe(wish: Wish): string = $wish.registers & " " & $wish.stack

proc arrange(computer: Computer; wish: Wish; reason: string) =
  ## Ask for a match, which may lead to messages.
  computer.memory.writeBytes(reasonAt, reason & "\0")
  computer.call(arrangeAt, {eax: wish.registers[0], edx: wish.registers[1],
                            ebx: wish.registers[2], ecx: wish.registers[3]}, wish.stack)

proc arrange(pair: Pair; wish: Wish; reason: string) =
  ## Ask both for the match, and go through all messages until it is arranged.
  proc begin(player: player.Player) =
    let answer = new Option[int32]
    player.answer = answer
    player.perform(proc () =
      player.computer.arrange(wish, reason)
      answer[] = some(0'i32))
  var isOver = pair.act(wish.describe, begin).isSome
  var hasSeenDraw = false
  while not isOver:
    if not hasSeenDraw and pair.original.has(drawButton):
      hasSeenDraw = true
      discard pair.press(drawButton, wish.describe)
    isOver = pair.press(doneControl, wish.describe).isSome

proc arrangeMany(computer: Computer): seq[Note] =
  ## So many matches for a few teams that they get into each other's way.
  let game = computer.memory.readGame
  var random = initRand(2)
  let teams = [random.pickTeams(game, crowdSize, false), random.pickTeams(game, crowdSize, true)]
  for i in 1 .. silentWishes:
    var wish = random.drawWish(game, teams)
    while game.isGreatEvening(CompetitionId(wish.stack[1]), wish.stack[2]): # which all are told of
      wish = random.drawWish(game, teams)
    if i mod 10 == 0: # as the World Cup does with the grounds of its host
      computer.memory.writeBytes(namedGroundAt, random.sample(groundOwners) & "\0")
    computer.arrange(wish, "")

suite "arranging matches":
  test "finds the same days and grounds, and tells the same":
    let pair = newPlainPair(mainMenu.makePath)
    let game = pair.original.computer.memory.readGame
    var random = initRand(1)
    let teams = [random.pickTeams(game, fewTeams, false), random.pickTeams(game, fewTeams, true)]
    for i in 1 .. shownWishes: pair.arrange(random.drawWish(game, teams), random.sample(reasons))
    pair.compareEverything

  for month in ["1997-08", "1998-02"]:
    test "finds days for many matches of a few teams from " & month:
      if fileExists(seasonFolder / month):
        let pair = newPlainPair(seasonFolder / month)
        pair.doBoth(arrangeMany)
        pair.compareEverything
      else: skip()

  test "makes the calendar of a new season":
    let path = findSeasonStart()
    if path.isSome:
      let pair = newPlainPair(path.get)
      for player in [pair.original, pair.port]: player.playDays(1)
      pair.compareEverything
    else: skip()
