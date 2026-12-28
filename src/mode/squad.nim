## Show the page of a team until the player leaves it.

import std/options
import ../sim/[availability, games, lineups, matches, named_values, squads, teams]
import ../ui/[bars, display, squad]
import backstage

const
  duringDragging = DragRanges(stopped: shirtTarget .. doneTarget) # nothing is dropped there
  seasonStart = (month: 7, day: 15) ## no match of the season is before it

proc listMembers(backstage: Backstage; game: Game; team: ClubId; topic: SquadTopic):
    seq[SquadMember] =
  ## The players in the order of what the list tells of them.
  for player in game.clubs[team].squadPlayers:
    var member = backstage.readMember(game, team, player, topic)
    member.measure = member.measureFor(topic, game.isNational(team), game.today.get)
    result.add member
  result.sortMembers

proc markBest(backstage: Backstage; game: Game; team: ClubId; members: var seq[SquadMember]) =
  ## Mark the best players of a team, so that the player knows whom to look out for.
  let best = if game.isLedByHuman(team): @[] else: members.findBest
  backstage.markPlayers(best)
  for member in members.mitems:
    if not member.player.isMadeUp: member.player.isMarked = member.id in best

proc findNotice(backstage: Backstage; game: Game; team: ClubId; member: SquadMember;
                nextMatch: Option[Fixture]; isCountryPlayingSoon: bool): Option[Notice] =
  ## The first thing to know about a player before the next match.
  let competition = if nextMatch.isSome: some(nextMatch.get.competition) else: none(CompetitionId)
  result = game.findNotice(team, member, competition, isCountryPlayingSoon,
                           backstage.readNews(team, member.id, nextMatch))
  if result.isNone and not game.isNational(team) and not game.isBorrowed(team, member.player) and
      backstage.isUnhappy(member.id):
    result = some(unhappy)

proc prepare(backstage: Backstage; game: var Game; team: ClubId; topic: SquadTopic): Squad =
  ## All that the page shows, with the players in their order.
  let today = game.today.get
  let competitions = backstage.listCompetitions(team, withTable = false)
  result = Squad(team: team, topic: topic, nextMatch: backstage.findNextMatch(team, today),
                 isCompetitionOpening: backstage.canOpenCompetition)
  if competitions.len > 0: result.competition = some(competitions[0])
  result.members = backstage.listMembers(game, team, topic)
  for i, member in result.members: game.clubs[team].squad[i] = some(member.id)
  backstage.storeClub(team, game.clubs[team])
  backstage.markBest(game, team, result.members)
  let isPlayingSoon = game.isNational(team) and backstage.isCountryPlayingSoon(team, today)
  for member in result.members:
    result.notices.add backstage.findNotice(game, team, member, result.nextMatch, isPlayingSoon)

func findMember(squad: Squad; target: int): Option[PlayerId] =
  ## The player whose number or name has this target.
  let place = target - (if target >= nameTarget: nameTarget else: shirtBoxTarget)
  if place < squad.members.len: some(squad.members[place].id) else: none(PlayerId)

func clickShirt(club: var Club; player: PlayerId; isRight: bool): bool =
  ## Give a player without a number the lowest free one, with the right button that of a substitute.
  ## That button also takes a number away. True if that changed anything.
  let number = club.findShirt(player)
  if number.isSome:
    if isRight: club.shirts[number.get].wearer = none(PlayerId)
    return isRight
  let free = club.findFreeShirt(first = if isRight: lineupSize + 1 else: 1)
  if free.isSome: club.giveShirt(free.get, player)
  free.isSome

func moveShirt(club: var Club; squad: Squad; picked: int; target: Option[int]): bool =
  ## Do what dragging one target onto another means. True if that changed anything. A number that is
  ## dragged away from its player is free again.
  let isFromList = picked < shirtTarget
  let number = if isFromList: club.findShirt(squad.findMember(picked).get)
               else: some(picked - shirtTarget + 1)
  let player = if target.isSome: squad.findMember(target.get) else: none(PlayerId)
  if number.isNone: return false
  if player.isSome: club.giveShirt(number.get, player.get)
  elif isFromList and target.isNone: club.shirts[number.get].wearer = none(PlayerId)
  else: return false
  true

proc waitForClick(display: Display; backstage: Backstage; game: var Game; squad: Squad): int =
  ## Let the player drag shirts and print, until a target is clicked that leads on.
  while true:
    result = display.ask
    if display.isDraggable(result):
      let target = display.askWhereDropped(duringDragging)
      template club: untyped = game.clubs[squad.team]
      let hasChanged =
        if target == some(result) and not backstage.ignoresShirtClicks:
          club.clickShirt(squad.findMember(result).get, display.wasRightButton)
        else: club.moveShirt(squad, result, target)
      if hasChanged:
        backstage.storeClub(squad.team, game.clubs[squad.team])
        display.change(shirtsPage(display.lettering, game, squad))
    elif result == ord(printButton): backstage.open(printoutOf, squad.team)
    else: return

proc findReport(backstage: Backstage; team: ClubId; today: Date; opponent: Option[ClubId]):
    Option[int] =
  ## The report of the last match of a team this season, if wanted against one opponent.
  var date = today
  while (date.month, date.day) != seasonStart or date == today:
    let match = backstage.findEarlierMatch(team, date)
    if match.isSome:
      let isWanted = opponent.isNone or opponent.get in match.get.teams
      if isWanted and match.get.report.isSome: return match.get.report
      date = match.get.date
    date = date.dayBefore
  none(int)

proc showReport(display: Display; backstage: Backstage; team: ClubId; today: Date;
                opponent: Option[ClubId]; missing: string) =
  ## Show the report of an earlier match, or say what is missing.
  let report = backstage.findReport(team, today, opponent)
  if report.isSome: backstage.openReport(report.get)
  else: display.tell(Message(team: team, text: missing, isLine: true))

proc showTables(display: Display; backstage: Backstage; team: ClubId) =
  ## Show the table of each competition that the team is in.
  let competitions = backstage.listCompetitions(team, withTable = true)
  for competition in competitions: backstage.openTable(competition, team)
  if competitions.len == 0:
    display.tell(Message(team: team, text: "No tables found", isLine: true))

proc showRelated(backstage: Backstage; game: Game; team: ClubId) =
  ## Show a country's younger team, or who came to a club and left it. A country without such a team
  ## has the button too, and nothing happens.
  let under21 = game.findUnder21(team)
  if under21.isSome: backstage.open(squadOf, under21.get)
  elif not game.isNational(team): backstage.open(transfersOf, team)

proc follow(display: Display; backstage: Backstage; game: Game; squad: Squad;
            button: SquadButton) =
  ## Show the page that a button leads to.
  let team = squad.team
  case button
  of generalButton: backstage.open(generalInfoOf, team)
  of relatedButton: backstage.showRelated(game, team)
  of reservesButton: backstage.open(squadOf, game.clubs[team].reserves.get)
  of tacticsButton: backstage.open(tacticsOf, team)
  of competitionButton: backstage.openCompetition(squad.competition.get)
  of meetingButton:
    display.showReport(backstage, team, game.today.get,
                       some(squad.nextMatch.get.opponentOf(team)),
                       "No stats available for previous meeting")
  of lastMatchButton:
    display.showReport(backstage, team, game.today.get, none(ClubId),
                       "No stats available for previous match")
  of fixturesButton: backstage.open(fixturesOf, team)
  of tablesButton: display.showTables(backstage, team)
  of applyButton: backstage.open(applicationTo, team)
  of oppositionButton: discard # as for names, its page has been shown already
  of topicButton, printButton: discard # they lead to no other page

proc showSquad*(display: Display; backstage: Backstage; team: ClubId) =
  ## Show the page of a team.
  var topic = low(SquadTopic)
  while true:
    backstage.choosePhoto(team)
    var game = backstage.readGame(team)
    let squad = backstage.prepare(game, team, topic)
    display.show(squadPage(display.lettering, game, squad))
    let number = display.waitForClick(backstage, game, squad)
    if number == doneTarget: return
    elif number == ord(topicButton):
      topic = topic.turned(if display.wasLeftHalf: -1 else: 1)
    elif number > ord(topicButton):
      display.follow(backstage, game, squad, SquadButton.clicked(number))
