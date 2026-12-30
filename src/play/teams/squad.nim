## Show the page of a team until the player leaves it.

import std/[options, sequtils]
import ../../sim/[bugs, games, lists, teams]
import ../../sim/matches/matches
import ../../sim/teams/[availability, lineups, squads]
import ../../ui/[display, languages, notices, page_parts, pictures, squad]
import ../../world/[player_facts, worlds]
import ../managers/manager_pages
import ../matches/tactics
import ../transfers/transfers
import ../doors
import team_pages

const
  duringDragging = DragRanges(stopped: shirtTarget .. doneTarget, # nothing is dropped there
                              goals: toSeq(shirtBoxTarget ..< nameTarget))
  seasonStart = (month: 7, day: 15) ## no match of the season is before it

proc listMembers*(world: World; team: ClubId; topic = low(SquadTopic);
                  kept: set[Bug] = {}): seq[SquadMember] =
  ## The players in the order of what the list tells of them.
  template game: untyped = world.game
  for player in toSeq(game.clubs[team].squadPlayers):
    var member = world.readMember(team, player, topic, kept)
    member.measure = member.measureFor(topic, game.isNational(team), game.today.get)
    result.add member
  result.sortMembers

func markBest(game: Game; team: ClubId; members: var seq[SquadMember]) =
  ## Give the best players of a team a star, so that the player knows whom to look out for.
  let best = if game.isLedByHuman(team): @[] else: members.findBest
  for member in members.mitems:
    if not member.player.isMadeUp: member.player.isMarked = member.id in best

proc remember(world: World; squad: Squad) =
  ## Leave the squad in the order of the page, and nobody else in the world with a star. This is
  ## what the original does.
  template game: untyped = world.game
  for i, member in squad.members: game.clubs[squad.team].squad[i] = some(member.id)
  for player in game.players.items.mitems: player.isMarked = false
  for member in squad.members:
    if member.player.isMarked and not member.player.isMadeUp:
      game.players[member.id].isMarked = true

proc findNotice(pages: TeamPages; member: SquadMember; squad: Squad;
                isCountryPlayingSoon: bool): Option[Notice] =
  ## The first thing to know about a player before the next match.
  let (world, team, match) = (pages.world, squad.team, squad.nextMatch)
  template game: untyped = world.game
  let competition = if match.isSome: some(match.get.competition) else: none(CompetitionId)
  result = game.findNotice(team, member, competition, isCountryPlayingSoon,
                           world.readNews(team, member.id, match))
  if result.isNone and not game.isNational(team) and not game.isBorrowed(team, member.player) and
      world.findComplaint(member.id, pages.kept).isSome:
    result = some(unhappy)

proc prepare(pages: TeamPages; team: ClubId; topic: SquadTopic): Squad =
  ## All that the page shows.
  let world = pages.world
  template game: untyped = world.game
  let today = game.today.get
  let competitions = world.listCompetitions(team, withTable = false)
  result = Squad(team: team, topic: topic, nextMatch: world.findNextMatch(team, today),
                 isCompetitionOpening: pages.canOpenCompetition)
  if competitions.len > 0: result.competition = some(competitions[0])
  result.members = world.listMembers(team, topic, pages.kept)
  game.markBest(team, result.members)
  if changedByLooking in pages.kept: world.remember(result)
  let isPlayingSoon = game.isNational(team) and world.isCountryPlayingSoon(team, today)
  for member in result.members:
    result.notices.add pages.findNotice(member, result, isPlayingSoon)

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

proc waitForClick(pages: TeamPages; squad: Squad): int =
  ## Let the player drag shirts, until a target is clicked that leads on.
  let (world, display) = (pages.world, pages.display)
  template club: untyped = world.game.clubs[squad.team]
  while true:
    result = display.ask
    if display.isDraggable(result):
      let target = display.askWhereDropped(duringDragging)
      let hasChanged =
        if target == some(result) and not pages.ignoresShirtClicks:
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

proc showReport(pages: TeamPages; team: ClubId; opponent: Option[ClubId]; missing: string) =
  ## Show the report of an earlier match, or say what is missing.
  let report = pages.world.findReport(team, opponent)
  if report.isSome:
    let shown = pages.world.reports[report.get - 1]
    pages.doors.openReport(shown)
  else: pages.display.tell(Message(team: team, text: missing, isLine: true))

proc showTables(pages: TeamPages; team: ClubId) =
  ## Show the table of each competition that the team is in.
  let competitions = pages.world.listCompetitions(team, withTable = true)
  for competition in competitions: pages.doors.openTable(competition, some(team))
  if competitions.len == 0:
    pages.display.tell(Message(team: team, text: tr"No tables found", isLine: true))

proc applyForJob(pages: TeamPages; team: ClubId) =
  ## Let one of the people who play ask the team for the job of its manager.
  let (world, display) = (pages.world, pages.display)
  if world.game.humans.len == 0:
    display.tell(needsManager())
    return
  let person = display.chooseManager(world.game)
  if person.isSome: pages.doors.applyForJob(person.get, team)

proc showRelated(pages: TeamPages; team: ClubId) =
  ## Show a country's younger team, or who came to a club and left it. A country without such a team
  ## has the button too, and nothing happens.
  let world = pages.world
  let under21 = world.game.findUnder21(team)
  if under21.isSome: pages.doors.openSquad(under21.get)
  elif not world.game.isNational(team):
    pages.display.showTeamTransfers(world.game, world.transfers, team)

proc follow(pages: TeamPages; squad: Squad; button: SquadButton) =
  ## Show the page that a button leads to.
  let (doors, team) = (pages.doors, squad.team)
  case button
  of generalButton: doors.openClubInfo(team)
  of relatedButton: pages.showRelated(team)
  of reservesButton: doors.openSquad(pages.world.game.clubs[team].reserves.get)
  of tacticsButton: pages.showTactics(TacticsRequest(team: team))
  of competitionButton: doors.openCompetition(squad.competition.get)
  of meetingButton:
    pages.showReport(team, some(squad.nextMatch.get.opponentOf(team)),
                     tr"No stats available for previous meeting")
  of lastMatchButton:
    pages.showReport(team, none(ClubId), tr"No stats available for previous match")
  of fixturesButton: doors.openFixtures(team)
  of tablesButton: pages.showTables(team)
  of applyButton: pages.applyForJob(team)
  of oppositionButton: discard # as for names, its page has been shown already
  of topicButton, printButton: discard # they lead to no other page

proc choosePhoto(pages: TeamPages; team: ClubId) =
  ## Put one of the team's photos behind the page. During a match there is one already.
  let club {.cursor.} = pages.world.game.clubs[team]
  if club.matchPhase == noMatch: pages.doors.showPhoto(@(club.groundPhotos))

proc showSquad*(pages: TeamPages; team: ClubId) =
  ## Show the page of a team.
  let (world, display) = (pages.world, pages.display)
  var topic = low(SquadTopic)
  while true:
    pages.choosePhoto(team)
    let squad = pages.prepare(team, topic)
    display.show(squadPage(display.lettering, world.game, squad))
    let number = pages.waitForClick(squad)
    if number == doneTarget: return
    elif number == ord(topicButton):
      topic = topic.turned(if display.wasLeftHalf: -1 else: 1)
    elif number > ord(topicButton): pages.follow(squad, SquadButton.clicked(number))
