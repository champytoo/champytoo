## The pages about a competition, against the original's.

import std/os
import host/[competition_info_bridge, computer, processor]
import original_saves/[addresses, game_reader, original_memory]
import sim/games
import comparison, fixture_walks, pairs, player, states, suites
from ui/competition_info import CompetitionTopic

const
  finalsAt = 0x5D4'u32 ## in a competition; each has 8 bytes
  nobody = -2'i16
  hostAt = 0x674'u32
  (homeAt, homeOtherAt, awayAt, awayOtherAt, drawnAt) =
    (0x20B'u32, 0x2FB'u32, 0x3EB'u32, 0x4DB'u32, 0x5D0'u32)
  nameForms = 4
  (previousControl, nextControl, firstTeam) = (0, 1, 2)
  # The original's list of the clubs in a table, which it makes anew each time.
  listOfClubTables: seq[Part] = @[(0x1EC7C8'u32, 127 * 6)]
  # Pages that others compare.
  elsewhere = {tables, playerTables, teamForm, attendance}
  # Pages that are left at once.
  onlyOpened = {nextFixtures, lastResults, tables, playerTables}

proc turnPages(pair: Pair; where: string) =
  ## Go to the last page of the list that is open, back again, and leave it.
  var count = 1
  if pair.original.has(nextControl) and pair.original.has(previousControl):
    pair.press(previousControl, where & ", before the first page")
    while true:
      let before = pair.original.pictureChecksum
      pair.press(nextControl, where & ", after page " & $count)
      if pair.original.pictureChecksum == before: break
      inc count
    if count > 1: pair.press(previousControl, where & ", back")
  pair.press(doneControl, where & ", the end")

proc readAbout(pair: Pair; id: CompetitionId; where: string; topics = {nextFixtures .. attendance}):
              set[CompetitionTopic] =
  ## Look at the page of a competition and at all that it leads to, of these topics.
  pair.begin(competitionPageAt, {eax: int(id)}, where)
  result = {}
  for topic in topics:
    if not pair.original.has(ord(topic)): continue
    result.incl topic
    let what = where & ", " & $topic
    pair.press(ord(topic), what)
    if topic in onlyOpened: pair.press(doneControl, what & ", the end")
    else: pair.turnPages(what)
  discard pair.press(doneControl, where & ", the end")

proc newInfoPair[T: State | string](snapshot: T;
                                    prepare: proc (memory: OriginalMemory) = nil): Pair =
  result = newPair(snapshot, prepare)
  result.ignoresAnswers = true

proc readList(pair: Pair; listing: Address; id: CompetitionId; where: string) =
  ## Open one of the lists as somebody else would, and see all of it.
  pair.begin(listing, {eax: int(id)}, where)
  pair.turnPages(where)

proc addWinners(memory: OriginalMemory; id: CompetitionId; count: int) =
  ## Let a competition be so old that its list needs a second page. In one year both teams have
  ## won, and in another nobody.
  let start = id.placeOf.address + finalsAt
  for i in 0'u32 ..< uint32(count):
    memory.write(start + 8 * i, uint8(98 - i))
    for team in 0'u32 .. 2: memory.write(start + 8 * i + 1 + 2 * team, int16(600 + 3 * i + team))
    memory.write(start + 8 * i + 7, uint8(i == 14))
  memory.write(start + 8 * 3 + 3, nobody)
  memory.write(start + 8 * 4 + 5, nobody)

proc drawTeams(memory: OriginalMemory; id: CompetitionId; ties: int; own: ClubId) =
  ## Let a cup have a draw in which some matches have to be replayed before it is known who is in
  ## the next round, and others were not played at all. A person's own team is in four of them.
  let start = id.placeOf.address
  memory.write(start + drawnAt, uint8(2 * ties))
  for tie in 0 ..< ties:
    let teams = [(homeAt, 620 + tie), (homeOtherAt, if tie mod 3 == 1: 640 + tie else: -1),
                 (awayAt, if tie mod 5 == 4: -1 else: 660 + tie),
                 (awayOtherAt, if tie mod 5 == 2: 680 + tie else: -1)]
    for (column, team) in teams: memory.write(start + column + uint32(2 * tie), int16(team))
  for (column, tie) in [(homeAt, 0), (homeOtherAt, 1), (awayAt, 3), (awayOtherAt, 2)]:
    memory.write(start + column + uint32(2 * tie), int16(own))

proc nameRounds(computer: Computer): seq[Note] =
  ## The name of every round of every competition in each form.
  result = @[]
  for id, competition in computer.memory.readGame.competitions:
    for round in 0 ..< competition.rounds.len:
      for form in 0 ..< nameForms:
        let name = computer.call(nameRoundAt, {eax: int(id), edx: round, ebx: form})
        result.add Note(what: $id & " " & $round & " " & $form,
                        result: computer.memory.readText(cast[Address](name)))

suite "the pages about a competition":
  test "say all there is to know about each":
    let pair = newInfoPair(seasonFolder / "1998-03")
    let game = pair.original.computer.memory.readGame
    var seen: set[CompetitionTopic]
    for id, competition in game.competitions:
      seen = seen + pair.readAbout(id, $id & " " & competition.name,
                                   {nextFixtures .. attendance} - elsewhere)
    check seen == {nextFixtures .. attendance} - elsewhere
    pair.compareEverything

  test "change with the season":
    for month in ["1997-08", "1998-06", "1998-07"]:
      let pair = newInfoPair(seasonFolder / month)
      let game = pair.original.computer.memory.readGame
      for competition in [worldCup, europeanQualifiers, uefaCup, faCup, englishPremier]:
        let id = game.famous[competition]
        discard pair.readAbout(id, month & " " & $competition,
                               {nextFixtures .. attendance} - elsewhere)
      if month == "1998-06": discard pair.readAbout(game.famous[englishSecond], "all of it")
      pair.compareEverything(listOfClubTables)

  test "find no results on the first day of a season":
    let pair = newInfoPair(seasonFolder / "1998-06",
                           proc (memory: OriginalMemory) = memory.goTo(16, 7))
    let game = pair.original.computer.memory.readGame
    for competition in [faCup, championsLeague]:
      discard pair.readAbout(game.famous[competition], "16 July, " & $competition,
                             {nextFixtures, lastResults})
    pair.compareEverything

  test "have their photos on the day of a match too":
    let pair = newInfoPair(matchDay)
    let game = pair.original.computer.memory.readGame
    for competition in [faCup, europeanSuperCup, uefaCup]:
      discard pair.readAbout(game.famous[competition], "match day, " & $competition,
                             {earlierWinners})
    pair.compareEverything

  test "show whose teams a person leads, and lead to the pages of teams":
    let pair = newInfoPair(severalManagers)
    let game = pair.original.computer.memory.readGame
    for competition in [faCup, englishLeagueCup, uefaCup, cupWinnersCup]:
      pair.readList(drawPageAt, game.famous[competition], $competition)
    pair.begin(finalsPageAt, {eax: int(game.famous[faCup])}, "winners")
    for team in firstTeam .. firstTeam + 1:
      pair.press(team, "a winner")
      pair.press(doneControl, "back to the winners")
    pair.press(doneControl, "the end")
    pair.compareEverything

  test "show draws in which some teams are not known yet":
    let pair = newInfoPair(severalManagers, proc (memory: OriginalMemory) =
      let game = memory.readGame
      let own = game.managers[game.humans[HumanId(0)].manager].club.get
      for (competition, ties) in [(faCup, 25), (uefaCup, 13), (worldCup, 12), (charityShield, 1)]:
        memory.drawTeams(game.famous[competition], ties, own))
    let game = pair.original.computer.memory.readGame
    for competition in [faCup, uefaCup, worldCup, charityShield]:
      pair.readList(drawPageAt, game.famous[competition], $competition)
    pair.compareEverything

  test "name every round":
    let pair = newInfoPair(seasonFolder / "1998-03")
    pair.doBoth(nameRounds)
    pair.compareEverything

  test "show the winners of twenty years, and nobody where nobody has won":
    let pair = newInfoPair(seasonFolder / "1998-03", proc (memory: OriginalMemory) =
      let game = memory.readGame
      memory.addWinners(game.famous[worldCup], 20)
      memory.addWinners(game.famous[faCup], 13)
      memory.addWinners(game.famous[uefaCup], 12)
      memory.write(game.famous[worldCup].placeOf.address + hostAt, 601'i16))
    let game = pair.original.computer.memory.readGame
    for competition in [worldCup, faCup, uefaCup, championsLeague]:
      pair.readList(finalsPageAt, game.famous[competition], $competition)
    for competition in [worldCup, europeanChampionship, uefaCup]:
      pair.readList(qualifiersAt, game.famous[competition], $competition & " qualifiers")
    pair.compareEverything
