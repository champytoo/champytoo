## The page of a team: its players, their shirts, and the ways to its other pages.

import std/[options, sequtils]
import ../sim/[clubs, games, teams]
import ../sim/matches/matches
import ../sim/teams/[availability, lineups, squads]
import languages, names, page, page_parts, wording

type
  Squad* = object
    ## What the page shows besides the game itself.
    team*: ClubId
    topic*: SquadTopic
    members*: seq[SquadMember] ## in their order on the page
    notices*: seq[Option[Notice]] ## what to know about each of them
    nextMatch*: Option[Fixture]
    competition*: Option[CompetitionId] ## the one that has a button
    isCompetitionOpening*: bool ## whether that button works
  SquadButton* = enum
    ## The numbers of the buttons, as targets.
    topicButton = 80, generalButton, relatedButton, tacticsButton, competitionButton,
    oppositionButton, meetingButton, lastMatchButton, fixturesButton, tablesButton, printButton,
    applyButton, reservesButton
  TopicText = object
    ## How the list speaks of a topic.
    title: Text
    hasDash: bool ## instead of 0
  MemberRow = object
    ## The parts of the list that belong to a player.
    shirt, notice, name, fact: Area

const
  # The first targets of each kind; those of the players and shirts follow each other.
  shirtBoxTarget* = 0
  nameTarget* = 32
  shirtTarget* = 64

  usualRows = 16
  usualMembers = 2 * usualRows ## The original has room and targets for no more, though a squad can
                               ## have some.
  (lateShirtBoxTarget, lateNameTarget) = (110, 120) ## of those after them
  listArea = area(10, 99, 589, 312)
  listMargin = 2
  rowWeights = [10, 7, 48, 24] ## of the parts of a row
  shirtsArea = area(602, 99, 29, 312)
  topBar = area(10, 65, 621, 31)
  lowerBar = area(10, 414, 621, 31)
  printArea = area(0, 0, 71, 21)
  applyArea = area(570, 40, 70, 21)
  smallStyle = style(tiny, white)

  topicTexts: array[SquadTopic, TopicText] = [
    TopicText(title: english"Playing Positions"),
    TopicText(title: english"Physical Condition", hasDash: true),
    TopicText(title: english"Morale Level"),
    TopicText(title: english"Player Form"),
    TopicText(title: english"Average Ratings", hasDash: true),
    TopicText(title: english"Goals Scored", hasDash: true),
    TopicText(title: english"Goal Assists", hasDash: true),
    TopicText(title: english"Man Of Match Awards", hasDash: true),
    TopicText(title: english"Disciplinary Points", hasDash: true),
    TopicText(title: english"Contract Ends", hasDash: true),
    TopicText(title: english"Weekly Wage", hasDash: true),
    TopicText(title: english"Estimated Value")]

func mark(notice: Notice): string =
  ## Three letters or less that stand beside a name.
  case notice
  of noWorkPermit: tr("Wp", context = "he has no work permit")
  of injury: tr("Inj", context = "he is injured")
  of suspension: tr("Sus", context = "he is suspended")
  of awayWithCountry: tr("Int", context = "he is with the team of his country")
  of neededByClub: tr("Clu", context = "his club needs him")
  of cupTied: tr("Cup", context = "he is cup tied")
  of justMoved: tr("Trd", context = "he was transferred too late to play")
  of foreigner: tr("Fgn", context = "he is a foreigner")
  of bidMade: tr("Bid", context = "a club has made a bid for him")
  of wanted: tr("Wnt", context = "another club wants him")
  of listed: tr("Lst", context = "he is transfer listed")
  of askedToLeave: tr("Req", context = "he has requested a transfer")
  of offeredForLoan: tr("Loa", context = "he is listed for loan")
  of contractEnding: tr("Ctr", context = "his contract ends")
  of unhappy: tr("Unh", context = "he is unhappy")

func noticeColors(notice: Notice): Colors =
  ## Red for what keeps him out of any match, blue for the rules of one, gray for rumors.
  case notice
  of noWorkPermit, injury, suspension, neededByClub: Colors(text: white, background: red)
  of awayWithCountry: Colors(text: black, background: gold)
  of cupTied, justMoved, foreigner: Colors(text: white, background: darkBlue)
  of bidMade, wanted, listed, askedToLeave, offeredForLoan, contractEnding, unhappy:
    Colors(text: softYellow, background: darkGray)

func shirtBoxOf(place: int): int =
  ## The target of the shirt number beside a player of the list, whose places count from 0.
  place + (if place < usualMembers: shirtBoxTarget else: lateShirtBoxTarget - usualMembers)

func nameOf(place: int): int =
  ## The target of his name.
  place + (if place < usualMembers: nameTarget else: lateNameTarget - usualMembers)

func listShirtBoxes*(): seq[int] = toSeq(0 ..< mostSquadPlayers).map(shirtBoxOf)
  ## All targets that a shirt number can be dropped on.

func findMember*(squad: Squad; target: int): Option[PlayerId] =
  ## The player whose shirt number or name has this target.
  for place, member in squad.members:
    if target in [place.shirtBoxOf, place.nameOf]: return some(member.id)
  none(PlayerId)

func memberRows(count: int): seq[MemberRow] =
  ## Where each of so many players is in the list: half of them at the left, half at the right.
  let across = listArea.inside(listMargin).across.split(@rowWeights & @rowWeights)
  let leftCount = (count + 1) div 2
  let down = listArea.inside(listMargin).down.split(max(usualRows, leftCount))
  result = @[]
  for i in 0 ..< count:
    let (first, row) = if i < leftCount: (0, down[i])
                       else: (rowWeights.len, down[i - leftCount])
    result.add MemberRow(shirt: area(across[first], row), notice: area(across[first + 1], row),
                         name: area(across[first + 2], row), fact: area(across[first + 3], row))

func addShirtBox(page: var Page; area: Area; text: string; style: Style; box: BoxColor;
                 number: Option[int]) =
  ## A shirt number, or room for one, that can be dragged if it has a target.
  page.addTextBox(area, text, style, box)
  if number.isSome:
    page.targets.add Target(number: number.get, area: area, box: some(box), isDraggable: true)

func addShirts(page: var Page; game: Game; squad: Squad) =
  ## Next to each player the number that he wears, and at the right all numbers, bright if they are
  ## free. A player who leads the team can drag both.
  template club: untyped = game.clubs[squad.team]
  let isOurs = game.isLedByHuman(squad.team)
  func target(number: int): Option[int] = (if isOurs: some(number) else: none(int))
  for i, row in memberRows(squad.members.len):
    let shirt = club.findShirt(squad.members[i].id)
    let color = if shirt.isNone: black elif shirt.get <= lineupSize: white else: gold
    page.addShirtBox(row.shirt, (if shirt.isSome: $shirt.get else: "---"), style(small, color),
                     box(darkBlue), target(i.shirtBoxOf))
  for i, area in shirtsArea.rows(shirtCount):
    let number = i + 1
    let color = if club.shirts[number].wearer.isSome: darkCyan else: cyan
    page.addShirtBox(area, $number, style(tiny, color),
                     box(if number <= lineupSize: blue else: darkBlue), target(shirtTarget + i))

func nameColor(game: Game; team: ClubId; member: SquadMember): PaletteColor =
  ## The color that shows what kind of player he is for this team.
  template player: untyped = member.player
  if game.isNational(team) and player.club.isSome and game.isLedByHuman(player.club.get): softYellow
  elif player.isMadeUp: paleGray
  elif not game.isPermitted(team, player): red
  elif game.isBorrowed(team, player): lightCyan
  elif game.isLentOut(team, player): darkCyan
  elif player.isMarked: white
  else: silver

func describeContractEnd(player: Player): string =
  if player.contractEnds.isSome: player.contractEnds.get.shortDate else: "0.0.00"

func describeFact(member: SquadMember; topic: SquadTopic): string =
  ## What the list tells of a player in the last part of his row.
  let number = int(member.measure)
  if topicTexts[topic].hasDash and member.measure == 0: return "-"
  case topic
  of playingPositions: member.player.describePositions
  of physicalCondition: $number & "%"
  of moraleLevel: number.describeMorale
  of playerForm: number.describeForm
  of averageRatings: describeRating(number)
  of goalsScored, goalAssists, manOfMatchAwards, disciplinaryPoints: $number
  of contractEnd: member.player.describeContractEnd
  of weeklyWage: describeMoney(member.measure)
  of estimatedValue: describePrice(member.measure)

func addMembers(page: var Page; game: Game; squad: Squad) =
  ## The name of each player, with what there is to know.
  for i, row in memberRows(squad.members.len):
    template member: untyped = squad.members[i]
    if squad.notices[i].isSome:
      let notice = squad.notices[i].get
      page.addTextBox(row.notice, notice.mark,
                      style(tiny, notice.noticeColors.text), box(notice.noticeColors.background))
    page.addTarget(i.nameOf, row.name, player = some(member.id))
    page.writeLeft(row.name, " " & (if member.player.isMarked: "*" else: "") &
                   member.player.shortName, style(large, game.nameColor(squad.team, member)))
    page.writeLeft(row.fact, member.describeFact(squad.topic), style(small, gold))

func barButton(button: SquadButton; texts: seq[string]; isWorking = true;
               club = none(ClubId)): BarButton =
  barButton(if isWorking: some(ord(button)) else: none(int), texts, tiny, silver, club = club)

func addTopic(page: var Page; area: Area; topic: SquadTopic) =
  ## The button that changes what the list tells, forward and back.
  let isUsual = topic == playingPositions
  let background = if isUsual: gray else: darkGray
  page.addButton(area, topicTexts[topic].title.tr.inRows, some(ord(topicButton)),
                 style(tiny, if isUsual: silver else: softYellow), box(background))
  page.addArrows(area, background)

func addTopBar(page: var Page; game: Game; squad: Squad) =
  ## The buttons above the list.
  template club: untyped = game.clubs[squad.team]
  var buttons = @[barButton(generalButton, tr"General Info".inRows)]
  let hasUnder21 = game.findUnder21(squad.team).isSome
  let related = if hasUnder21: tr"Under 21 Squad" else: tr"Transfer Ins/Outs"
  buttons.add barButton(relatedButton, related.inRows)
  if club.reserves.isSome:
    buttons.add barButton(reservesButton, @[club.englishShortName, tr"B Squad"])
  buttons.add barButton(tacticsButton, tr"Match Tactics".inRows)
  if squad.competition.isSome:
    buttons.add barButton(competitionButton,
                          @(game.competitions[squad.competition.get].name.splitRows),
                          isWorking = squad.isCompetitionOpening)
  let places = topBar.columns(buttons.len + 1)
  page.addTopic(places[0], squad.topic)
  page.addBar(places[1].upTo(places[^1]), buttons)

func addLowerBars(page: var Page; squad: Squad) =
  ## The buttons below the list.
  let hasMatch = squad.nextMatch.isSome
  let opponent = if hasMatch: some(squad.nextMatch.get.opponentOf(squad.team)) else: none(ClubId)
  page.addBar(lowerBar, [
    barButton(oppositionButton, tr"Opposition Squad".inRows, isWorking = hasMatch, club = opponent),
    barButton(meetingButton, tr"Previous Meeting".inRows, isWorking = hasMatch),
    barButton(lastMatchButton, tr"Previous Match".inRows),
    barButton(fixturesButton, tr"Fixtures & Results".inRows),
    barButton(tablesButton, tr"View Tables".inRows)])
  page.addDone

func squadPage*(lettering: Lettering; game: Game; squad: Squad): Page =
  ## The whole page.
  template club: untyped = game.clubs[squad.team]
  result = newPage(lettering)
  let textColor = if club.homeColors.text == 0: softYellow else: club.homeColors.text
  result.addTitle(tr("{club} Squad", club = club.englishLongName),
                  Colors(text: textColor, background: club.homeColors.background))
  result.addToday(game)
  result.addButton(printArea, [tr"Print"], some(ord(printButton)), smallStyle, box(gray))
  if game.isPlayed(squad.team) and club.manager.isNone and not club.isReserveTeam:
    result.addButton(applyArea, [tr("Apply", context = "for a job")], some(ord(applyButton)),
                     smallStyle, box(gray))
  result.addTopBar(game, squad)
  result.addShade(listArea)
  result.addShirts(game, squad)
  result.addMembers(game, squad)
  result.addLowerBars(squad)
  if squad.members.len > 0:
    let isOwn = game.isLedByHuman(squad.team)
    result.opening.start = some(if isOwn: shirtBoxTarget else: nameTarget)

func shirtsPage*(lettering: Lettering; game: Game; squad: Squad): Page =
  ## Only what changes with the numbers of the shirts.
  result = newPage(lettering)
  result.addShirts(game, squad)
