## Show the page of a team until the player leaves it.

import std/[options, sequtils]
import ../mode/[manager_choice, tactics, transfers]
import ../sim/[availability, games, lineups, matches, named_values, squads, teams]
import ../ui/[bars, display, ground_photos, notices, squad]
import ../world/[fixture_facts, player_facts]
import ../world/worlds except Desk
import doors, own_backstage

const
  duringDragging = DragRanges(stopped: shirtTarget .. doneTarget) # nothing is dropped there
  seasonStart = (month: 7, day: 15) ## no match of the season is before it

proc listMembers(world: World; team: ClubId; topic: SquadTopic): seq[SquadMember] =
  ## The players in the order of what the list tells of them.
  template game: untyped = world.game
  for player in toSeq(game.clubs[team].squadPlayers):
    var member = world.readMember(team, player, topic)
    member.measure = member.measureFor(topic, game.isNational(team), game.today.get)
    result.add member
  result.sortMembers

proc markBest(world: World; team: ClubId; members: var seq[SquadMember]) =
  ## Give the best players of a team a star, and nobody else, so that the player knows whom to look
  ## out for.
  let best = if world.game.isLedByHuman(team): @[] else: members.findBest
  for player in world.game.players.items.mitems: player.isMarked = false
  for id in best: world.game.players[id].isMarked = true
  for member in members.mitems:
    if not member.player.isMadeUp: member.player.isMarked = member.id in best

proc findNotice(backstage: OwnBackstage; member: SquadMember; squad: Squad;
                isCountryPlayingSoon: bool): Option[Notice] =
  ## The first thing to know about a player before the next match.
  let (world, team, match) = (backstage.world, squad.team, squad.nextMatch)
  template game: untyped = world.game
  let competition = if match.isSome: some(match.get.competition) else: none(CompetitionId)
  result = game.findNotice(team, member, competition, isCountryPlayingSoon,
                           world.readNews(team, member.id, match))
  if result.isNone and not game.isNational(team) and not game.isBorrowed(team, member.player) and
      world.findComplaint(member.id, backstage.overflowsDemands).isSome:
    result = some(unhappy)

proc prepare(backstage: OwnBackstage; team: ClubId; topic: SquadTopic): Squad =
  ## All that the page shows. The squad keeps the order that its players have there.
  let world = backstage.world
  template game: untyped = world.game
  let today = game.today.get
  let competitions = world.listCompetitions(team, withTable = false)
  result = Squad(team: team, topic: topic, nextMatch: world.findNextMatch(team, today),
                 isCompetitionOpening: backstage.canOpenCompetition)
  if competitions.len > 0: result.competition = some(competitions[0])
  result.members = world.listMembers(team, topic)
  for i, member in result.members: game.clubs[team].squad[i] = some(member.id)
  world.markBest(team, result.members)
  let isPlayingSoon = game.isNational(team) and world.isCountryPlayingSoon(team, today)
  for member in result.members:
    result.notices.add backstage.findNotice(member, result, isPlayingSoon)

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

proc waitForClick(backstage: OwnBackstage; squad: Squad): int =
  ## Let the player drag shirts, until a target is clicked that leads on.
  let (world, display) = (backstage.world, backstage.display)
  template club: untyped = world.game.clubs[squad.team]
  while true:
    result = display.ask
    if display.isDraggable(result):
      let target = display.askWhereDropped(duringDragging)
      let hasChanged =
        if target == some(result) and not backstage.ignoresShirtClicks:
          club.clickShirt(squad.findMember(result).get, display.wasRightButton)
        else: club.moveShirt(squad, result, target)
      if hasChanged: display.change(shirtsPage(display.lettering, world.game, squad))
    elif result != ord(printButton): return # nobody has a printer like that any more

func findReport(world: World; team: ClubId; opponent: Option[ClubId]): Option[int] =
  ## The report of the last match of a team this season, if wanted against one opponent.
  let today = world.game.today.get
  var date = today
  while (date.month, date.day) != seasonStart or date == today:
    let match = world.findEarlierMatch(team, date)
    if match.isSome:
      let isWanted = opponent.isNone or opponent.get in match.get.teams
      if isWanted and match.get.report.isSome: return match.get.report
      date = match.get.date
    date = date.dayBefore
  none(int)

proc showReport(backstage: OwnBackstage; team: ClubId; opponent: Option[ClubId]; missing: string) =
  ## Show the report of an earlier match, or say what is missing.
  let report = backstage.world.findReport(team, opponent)
  if report.isSome:
    let shown = backstage.world.reports[report.get - 1]
    backstage.doors.openReport(shown)
  else: backstage.display.tell(Message(team: team, text: missing, isLine: true))

proc showTables(backstage: OwnBackstage; team: ClubId) =
  ## Show the table of each competition that the team is in.
  let competitions = backstage.world.listCompetitions(team, withTable = true)
  for competition in competitions: backstage.doors.openTable(competition, some(team))
  if competitions.len == 0:
    backstage.display.tell(Message(team: team, text: "No tables found", isLine: true))

proc applyForJob(backstage: OwnBackstage; team: ClubId) =
  ## Let one of the people who play ask the team for the job of its manager.
  let (world, display) = (backstage.world, backstage.display)
  if world.game.humans.len == 0:
    display.tell(needsManager)
    return
  let person = display.chooseManager(world.game)
  if person.isSome: backstage.doors.applyForJob(person.get, team)

proc showRelated(backstage: OwnBackstage; team: ClubId) =
  ## Show a country's younger team, or who came to a club and left it. A country without such a team
  ## has the button too, and nothing happens.
  let world = backstage.world
  let under21 = world.game.findUnder21(team)
  if under21.isSome: backstage.doors.openSquad(under21.get)
  elif not world.game.isNational(team):
    backstage.display.showTeamTransfers(world.game, world.transfers, team)

proc follow(backstage: OwnBackstage; squad: Squad; button: SquadButton) =
  ## Show the page that a button leads to.
  let (doors, team) = (backstage.doors, squad.team)
  case button
  of generalButton: doors.openClubInfo(team)
  of relatedButton: backstage.showRelated(team)
  of reservesButton: doors.openSquad(backstage.world.game.clubs[team].reserves.get)
  of tacticsButton: backstage.display.showTactics(backstage, TacticsRequest(team: team))
  of competitionButton: doors.openCompetition(squad.competition.get)
  of meetingButton:
    backstage.showReport(team, some(squad.nextMatch.get.opponentOf(team)),
                         "No stats available for previous meeting")
  of lastMatchButton:
    backstage.showReport(team, none(ClubId), "No stats available for previous match")
  of fixturesButton: doors.openFixtures(team)
  of tablesButton: backstage.showTables(team)
  of applyButton: backstage.applyForJob(team)
  of oppositionButton: discard # as for names, its page has been shown already
  of topicButton, printButton: discard # they lead to no other page

proc choosePhoto(backstage: OwnBackstage; team: ClubId) =
  ## Put one of the team's photos behind the page. During a match there is one already.
  let club {.cursor.} = backstage.world.game.clubs[team]
  if club.matchPhase == noMatch: backstage.doors.showPhoto(@(club.groundPhotos))

proc showSquad*(backstage: OwnBackstage; team: ClubId) =
  ## Show the page of a team.
  let (world, display) = (backstage.world, backstage.display)
  var topic = low(SquadTopic)
  while true:
    backstage.choosePhoto(team)
    let squad = backstage.prepare(team, topic)
    display.show(squadPage(display.lettering, world.game, squad))
    let number = backstage.waitForClick(squad)
    if number == doneTarget: return
    elif number == ord(topicButton):
      topic = topic.turned(if display.wasLeftHalf: -1 else: 1)
    elif number > ord(topicButton): backstage.follow(squad, SquadButton.clicked(number))
