## The matches of a team with the friendly ones, the rules of a match, draws, and what is told of
## the next match: pictures, controls and answers have to be the original's.

import std/[os, random]
import host/[arranging_bridge, computer, fixture_pages_bridge, live_fixtures, processor]
import original_saves/[game_reader, original_memory]
import sim/[fixtures, games]
import fixture_pairs, fixture_walks, known_runs, pairs, player, states, suites

const
  (homeButton, awayButton, cancelButton, playedButton, seasonButton) = (1, 2, 3, 4, 5)
  (previousTeamPage, nextTeamPage) = (6, 7)
  (opponentName, matchReport, offeredMatch) = (10, 30, 50) ## the first control of these kinds
  daysOnPage = 15
  drawButton = 2
  teamsOnPage = 45
  pages = 5 ## of the calendar, in which a friendly match is looked for
  rivals = [0, 1] ## Barnsley and Bournemouth, which other people manage
  (noButton, yesButton) = (0, 1)
  months = ["1997-08", "1998-02"]

func daysToTell(): seq[(int, int)] =
  ## Backward through the time before the season, so that each match is told of on the last day that
  ## it can be. Then some others.
  for day in countdown(20, 1): result.add (day, 8)
  for day in countdown(31, 16): result.add (day, 7)
  result.add [(24, 12), (20, 1), (5, 5)]

proc forgetAnnouncements(memory: OriginalMemory) =
  ## Let nobody have heard yet when any match is.
  var date = Date(day: 16, month: 7, year: memory.readGame.season)
  while not date.isEndOfSeason:
    for fixture in memory.readFixtures(date):
      var forgotten = fixture
      forgotten.isAnnounced = false
      memory.changeFixture(forgotten)
    date = date.dayAfter

suite "the matches of a team":
  for month in months:
    comparedTest "show the matches of a team from " & month:
      if fileExists(seasonFolder / month):
        let pair = newFixturePair(seasonFolder / month)
        let game = pair.original.computer.memory.readGame
        for name in ["Arsenal", "England", "Barnsley", "Barcelona", "Wales"]:
          let where = "matches of " & name
          pair.begin(teamPageAt, {eax: int(game.findTeam(name))}, where)
          for number in [nextTeamPage, previousTeamPage, previousTeamPage, seasonButton,
                         seasonButton, nextTeamPage, nextTeamPage, previousTeamPage]:
            pair.press(number, where & " after " & $number)
          pair.readReports(matchReport, where)
          pair.press(playedButton, where)
          pair.readReports(matchReport, where)
          pair.finish(where)
        pair.compareEverything
      else: skip()

  comparedTest "let the player arrange friendly matches and call them off":
    let pair = newFixturePair(severalManagers.makePath)
    let game = pair.original.computer.memory.readGame
    let team = game.findTeam(arsenal)
    var random = initRand(4)
    let where = "friendly matches"
    pair.begin(teamPageAt, {eax: int(team)}, where)
    pair.press(seasonButton, where)
    var offers = 0
    for attempt in 1 .. 24:
      pair.press(random.sample([homeButton, awayButton]), where & " choice")
      let choice = if attempt mod 4 == 0: random.sample(rivals) else: random.rand(teamsOnPage - 1)
      pair.press((if attempt == 3: doneControl else: choice), where & " chosen")
      for i in 1 .. random.rand(pages): pair.press(nextTeamPage, where & " later")
      let days = pair.pickControls(offeredMatch, daysOnPage)
      if days.len == 0: continue
      inc offers
      pair.press(random.sample(days), where & " offer")
      while not pair.original.has(seasonButton):
        pair.press((if random.rand(3) > 0: yesButton else: noButton), where & " answer")
    check offers >= 5
    for attempt in 1 .. 20:
      for i in 1 .. pages: pair.press(previousTeamPage, where & " back")
      for i in 1 .. random.rand(pages): pair.press(nextTeamPage, where & " later")
      pair.press(cancelButton, where & " cancel")
      let named = pair.pickControls(opponentName, daysOnPage)
      if named.len == 0: continue
      pair.press(random.sample(named), where & " to call off")
      while not pair.original.has(seasonButton):
        pair.press((if pair.original.has(yesButton): yesButton else: doneControl),
                   where & " called off")
    pair.press(cancelButton, where & " cancel")
    pair.press(cancelButton, where & " cancel no more")
    pair.finish(where)
    check pair.original.computer.memory.readGame.clubs[team].cancelledFriendlies > 1
    pair.compareEverything

  comparedTest "tell when the next match is":
    let pair = newFixturePair(severalManagers.makePath)
    for player in pair.players: player.computer.memory.forgetAnnouncements
    var told = 0
    for (day, month) in daysToTell():
      for player in pair.players: player.computer.memory.goTo(day, month)
      let where = "next match after " & $day & "." & $month
      if pair.open(nextMatchesAt, @[], @[], where):
        inc told
        pair.finish(where)
    check told > 1
    pair.compareEverything

  comparedTest "show the rules of the matches of each round":
    let pair = newFixturePair(mainMenu.makePath)
    let game = pair.original.computer.memory.readGame
    for id, competition in game.competitions:
      for number in 0 .. max(competition.rounds.high, 0):
        if competition.kind == league and number > 1: break # all others are the same
        let where = "rules of " & competition.name & " " & $number
        if pair.open(rulesAt, @[(eax, int(id)), (edx, number)], @[], where): pair.finish(where)
    pair.compareEverything

  comparedTest "tell who was drawn":
    let pair = newFixturePair(mainMenu.makePath)
    let game = pair.original.computer.memory.readGame
    var random = initRand(3)
    let own = game.findTeam(arsenal)
    for id, competition in game.competitions:
      for attempt in 1 .. 3:
        var teams: array[4, int] # each side, and the other team that it can still be
        for i, team in teams.mpairs:
          team = if i mod 2 == 0 or random.rand(2) > 0: random.rand(500) else: anything
        teams[random.sample([0, 2])] = int(own)
        let where = "draw of " & competition.name & " " & $teams
        if pair.open(tellDrawAt, @[(eax, int(id)), (edx, teams[0]), (ebx, teams[1]),
                                   (ecx, teams[2])], @[teams[3]], where):
          if attempt == 1 and pair.original.has(drawButton):
            pair.press(drawButton, where & " with the whole draw")
          pair.finish(where)
    pair.compareEverything
