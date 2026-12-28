## The pages of teams and players on a world without the original: what they learn there and what
## they change is the same as in the original's memory.

import std/[options, os]
import both_backstages, pairs, states, suites
import mode/[backstage, player, squad, tactics]
import sim/[availability, games, matches, squads, teams]
import ui/[bars, display]
import ui/squad as squadPage
from ui/tactics as board import formationTarget, placeTarget, playerTarget, styleTarget,
    undoTarget
from ui/player import PlayerTopic
import world/worlds

template compare(both: Both; name: string; question: untyped): untyped =
  let difference = both.findDifference(proc (backstage {.inject.}: Backstage): auto = question)
  if difference != "": return name & difference

proc compareTeams(both: Both; step: int): string =
  let today = both.world.game.today.get
  result = ""
  for number in countup(0, both.world.game.clubs.len - 1, step):
    let team = ClubId(number)
    let name = both.world.game.clubs[team].longName & ": "
    both.compare(name & "competitions", backstage.listCompetitions(team, withTable = false))
    both.compare(name & "tables", backstage.listCompetitions(team, withTable = true))
    both.compare(name & "next match", backstage.findNextMatch(team, today))
    both.compare(name & "last match", backstage.findEarlierMatch(team, today))
    both.compare(name & "country", backstage.isCountryPlayingSoon(team, today))

proc comparePlayers(both: Both; step: int): string =
  result = ""
  for number in countup(0, both.world.game.players.len - 1, step):
    let player = PlayerId(number)
    let name = both.world.game.players[player].secondName & ": "
    both.compare(name & "transfers", backstage.readTransferNews(player))
    both.compare(name & "mood", backstage.isUnhappy(player))
    both.compare(name & "career", backstage.readCareer(player))

proc compareWanted(both: Both; step: int): string =
  ## Those at the top and at the bottom of what counts in a shortlist.
  result = ""
  for number in countup(0, both.world.game.clubs.len - 1, step):
    for place in [0, 4, 5]:
      let wanted = both.world.game.clubs[ClubId(number)].shortlist[place].player
      if wanted.isNone: continue
      let player = wanted.get
      both.compare($player & " is wanted: ", backstage.readTransferNews(player))

proc compareSquad(both: Both; team: ClubId): string =
  ## All that the page of a team asks and stores.
  let name = both.world.game.clubs[team].longName & ": "
  let today = both.world.game.today.get
  result = ""
  both.fillUp(team)
  both.compare(name & "game", backstage.readGame(team))
  let club = both.world.game.clubs[team]
  let nextMatch = both.own.findNextMatch(team, today)
  for player in club.squadPlayers:
    let id = player
    both.compare(name & "player", backstage.readGame(id).players[id])
    both.compare(name & "news", backstage.readNews(team, id, nextMatch))
    both.compare(name & "career", backstage.readCareer(id))
    both.compare(name & "member",
                 backstage.readMember(backstage.readGame(team), team, id, estimatedValue))
  both.sendGuestsAway(team)

proc findDifference(month: string): string =
  ## Compare some of everything on the first day of a month, if it was recorded.
  if not fileExists(seasonFolder / month): return
  let both = newBoth(restoreFrom(seasonFolder / month, originalOnly))
  defer: both.close
  result = both.compareTeams(step = 53)
  if result == "": result = both.comparePlayers(step = 307)
  if result == "": result = both.compareWanted(step = 41)
  for team in countup(3, 900, 224):
    if result == "" and both.world.game.isReal(ClubId(team)):
      result = both.compareSquad(ClubId(team))
  if result == "": result = both.findDifference

proc findDifferentSquadPage(both: Both; team: ClubId): string =
  ## All topics of the page of a team, and what dragging shirts does.
  const
    (shirt, name) = (squadPage.shirtTarget, squadPage.nameTarget)
    drags = [shirt + 3, name + 2, shirt + 3, name + 5, shirtBoxTarget, name + 1]
  var clicks: seq[int]
  for topic in SquadTopic: clicks.add ord(topicButton)
  clicks.add drags
  both.fillUp(team)
  result = both.findDifferentPage(clicks & doneTarget,
    proc (display: Display; backstage: Backstage) = display.showSquad(backstage, team))
  both.sendGuestsAway(team)

proc findDifferentPlayerPage(both: Both; player: PlayerId): string =
  var clicks: seq[int]
  for topic in countdown(high(PlayerTopic), low(PlayerTopic)): clicks.add ord(topic)
  both.findDifferentPage(clicks & doneTarget, proc (display: Display; backstage: Backstage) =
    display.showPlayer(backstage, player, hidesWorstMood = false, hasEmptyPage = false))

proc findDifferentTacticsPage(both: Both; team: ClubId): string =
  let clicks = [formationTarget, styleTarget, undoTarget, playerTarget + 4, placeTarget + 7,
                doneTarget]
  both.findDifferentPage(clicks, proc (display: Display; backstage: Backstage) =
    display.showTactics(backstage, TacticsRequest(team: team)))

proc findDifferentPage(state: State): string =
  ## Leaf through the pages of some teams and players.
  let both = newBoth(restore(state, originalOnly))
  defer: both.close
  for number in countup(1, 300, 92):
    let team = ClubId(number)
    if result != "" or not both.world.game.isReal(team): continue
    result = both.findDifferentSquadPage(team)
    let club = both.world.game.clubs[team]
    if result == "" and club.squadSize > 0:
      result = both.findDifferentPlayerPage(club.squad[0].get)
    if result == "": result = both.findDifferentTacticsPage(team)
  if result == "": result = both.findDifference

proc findDifferentMatch(): string =
  ## Look at a match in progress, and change both teams.
  let both = newBoth(restore(inMatch, originalOnly), inMatch = true)
  defer: both.close
  both.compare("match", backstage.readMatch)
  for side in MatchSide:
    let team = both.world.current.match.teams[side].club.get
    both.compare("ratings", block:
      backstage.ratePlayers
      backstage.readReport)
    both.compare("change of " & $side, block:
      var club = backstage.readGame(team).clubs[team]
      club.captain = 0
      swap(club.shirts[2].wearer, club.shirts[7].wearer)
      backstage.storeClub(team, club)
      backstage.settleChange(homeSide))
    both.compare("effort", block:
      var match = backstage.readMatch
      match.teams[side].effort = 77
      backstage.storeMatch(match)
      backstage.readMatch)
  both.findDifference(inMatch = true)

proc countPagesWithoutYoungTeam(): int =
  ## Press the button for the younger team on the page of a country that has none.
  let both = newBoth(restore(mainMenu, originalOnly))
  defer: both.close
  template game: untyped = both.world.game
  for id in game.clubs.ids:
    if game.isNational(id) and not game.clubs[id].isUnder21 and game.findUnder21(id).isNone:
      return both.read([ord(relatedButton), doneTarget],
        proc (display: Display; backstage: Backstage) = display.showSquad(backstage, id)).len
  0

suite "the port's own backstage":
  test "changes a match in the same way":
    check findDifferentMatch() == ""
  test "shows the same pages":
    check findDifferentPage(severalManagers) == ""
  test "knows the same of teams, players and squads":
    check findDifference("1998-03") == ""

  test "leads nowhere from a country without a younger team":
    check countPagesWithoutYoungTeam() == 2 # its own page twice
