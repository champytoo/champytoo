## The page of a player, and the one with all that can be done about him.

import std/[options, sequtils, unicode]
import ../sim/[games, teams]
import ../sim/players/[bans, careers, injuries, skills]
import ../sim/teams/[availability, formations, squads]
import ../sim/transfers/player_choices
import languages, names, page, page_parts, transfers, wording

# --- Player facts ---
# The parts of a player's page about his health and bans, his contract, and his future.

type Fact* = tuple[name, text: string]
  ## A line of such a part. Without a name it goes on with what is above it.

const
  factsArea = area(20, 170, 601, 186)
  factRows = 11
  factWeights = [3, 5]
  clausesRow = 3 ## at the earliest
  nothing = "-"
  banNames: array[BanKind, Text] = [
    english"Domestic bans", english"European bans", english"International bans"]
  bonusTexts*: array[Bonus, Text] = [
    english"a win bonus", english"a goal bonus", english"a promotion bonus",
    english"a domestic trophy bonus", english"a European trophy bonus"]
  clauseTexts: array[ReleaseClause, Text] = [
    english"a big-club release clause", english"a relegation release clause",
    english"a non-promotion release clause", english"a free transfer on expiry",
    english"a management job offer release clause"]
  statusTexts: array[TransferStatus, Text] = [
    english"Unknown", english"Transfer listed by club", english"Transfer listed by request",
    english"Listed for loan", english"On a free transfer", english"Unavailable"]

func describeInjury(player: Player): string =
  if player.daysInjured == 0: tr("None", context = "no injuries")
  elif player.isInjuryKnown: tr("Suffering from {injury}", injury = player.injury.trName)
  else: tr("Suffering from {injury}", injury = player.injury.bodyPart.trName)

func describeBan(ban: Ban; today: Date): string =
  let matches = trCount(ban.matches, "{number} match", "{number} matches",
                        number = ban.matches.spell)
  case ban.state(today)
  of notBanned: nothing
  of bannedNow: tr("Suspended for {matches}", matches = matches)
  of bannedLater: tr("Suspended for {matches} starting {day}", matches = matches,
                     day = ban.start.get.describeDay)

func listHealth(player: Player; today: Date): seq[Fact] =
  ## What keeps him from playing.
  let isInjured = player.daysInjured != 0
  result.add (tr"Injuries", player.describeInjury)
  result.add (tr"Period out",
              if not isInjured: nothing
              elif not player.isInjuryKnown: tr"Not yet known"
              else: player.daysInjured.describeAbsence.capitalize)
  result.add (tr"Physical condition",
              if isInjured: nothing else: $player.physicalCondition & "%")
  for kind, ban in player.bans: result.add (banNames[kind].tr, ban.describeBan(today))

func describeContractEnd(player: Player): string =
  if not player.isContractOver and player.contractEnds.isSome:
    let day = player.contractEnds.get.shortDate
    if player.hasWorkPermit: day else: tr("{day} No Work Permit", day = day)
  elif player.transferStatus == released: nothing
  else: tr"Out of contract"

func addTerms(facts: var seq[Fact]; name: string; terms: seq[string]) =
  ## Some of what a contract says, a line for each.
  for i, term in terms:
    facts.add (if i == 0: (name, term.capitalize) else: ("", "+ " & term))
  if terms.len == 0: facts.add (name, nothing)

func listContract(player: Player): seq[Fact] =
  ## What binds him to his club.
  var bonuses, clauses: seq[string]
  if not player.isContractOver:
    for bonus in player.bonuses: bonuses.add bonusTexts[bonus].tr
    for clause in player.clauses: clauses.add clauseTexts[clause].tr
  result.add (tr"Contract expires", player.describeContractEnd)
  result.add (tr"Basic wage", if player.isContractOver: nothing
                              elif player.wage == 0: ""
                              else: player.wage.describeMoney)
  result.addTerms(tr"Bonuses", bonuses)
  while result.len < clausesRow: result.add ("", "")
  result.addTerms(tr"Clauses", clauses)

func listFuture(player: Player; news: TransferNews): seq[Fact] =
  ## Whether he may leave, and what for.
  func orNothing(text: string): string = (if text == "": nothing else: text)
  @[(tr"Availability", statusTexts[player.transferStatus].tr),
    (tr"Value", news.value.describePrice),
    (tr"Firm offers", news.bidders.orNothing),
    (tr("Interested", context = "the clubs that think of buying a player"),
     news.suitors.orNothing),
    (tr"Future", if news.complaint != "": news.complaint
                 elif player.transferStatus == released: nothing
                 else: tr"Happy to stay at the club")]

func addFacts(page: var Page; facts: seq[Fact]) =
  ## The lines, in rows of their own that are all there. More than fit are left out.
  for row, line in factsArea.rows(factRows):
    let columns = line.columns(factWeights)
    for column in columns: page.addPanel(column)
    if row < facts.len:
      page.writeLeft(columns[0], "  " & facts[row].name, style(small, silver).onShade)
      page.writeLeft(columns[1], "  " & facts[row].text, style(small, gold).onShade)

# --- Player records ---
# The parts of a player's page about what he did in his matches: this season, and before.

type CareerView* = object
  ## A page of a player's career.
  career*: Career
  shown*: int ## the number of the page, from 1
  hasEmptyPage*: bool ## whether a page without seasons comes when the last one is full

const
  heads = [english"Apps", english"Goals", english"Assts", english"MoM", english"Yel", english"Red",
           english"Dsp", english"AvR"]
  listMargin = 2
  seasonArea = area(20, 360, 601, 76)
  seasonWeights = [4, 3, 1, 1, 1, 1, 1, 1, 1, 1]
  firstSeasonColumn = 2 ## with a head
  careerArea = area(20, 170, 601, 266)
  careerWeights = [4, 12, 5, 3, 3, 3, 3, 3, 3, 3, 3]
  firstCareerColumn = 3
  seasonsPerPage = 12
  missing = "-"
  noRating = "----"

func addHeads(page: var Page; columns: openArray[Area]) =
  for i, column in columns:
    page.addButton(column, [heads[i].tr], none(int), style(tiny, silver), box(gray))

func addNumbers(page: var Page; columns: openArray[Area]; numbers: openArray[string];
                color: PaletteColor) =
  for i, number in numbers: page.writeCentered(columns[i], [number], style(small, color))

func addRating(page: var Page; area: Area; record: PlayingRecord; color: PaletteColor) =
  ## The average rating, or dashes without one.
  let rating = record.averageRating
  let isKnown = rating.isSome and record.ratingSum != 0
  page.addButton(area, [if isKnown: describeRating(rating.get) else: noRating], none(int),
                 style(small, if isKnown: color else: black), box(darkBlue))

func numbersOf(record: PlayingRecord; goals: int): seq[string] =
  ## What stands below the heads, but for the rating.
  @[$record.games, $goals, $record.assists, $record.bestMan, $record.yellowCards,
    $record.redCards, $record.discipline]

func addSeasonRecord(page: var Page; player: Player) =
  ## What he did this season. Only domestic matches have disciplinary points.
  page.addShade(seasonArea)
  let lines = seasonArea.inside(listMargin).rows(4)
  let headLine = lines[0].columns(seasonWeights)
  page.writeLeft(headLine[0], " " & tr"Stats this season", style(small, paleGray))
  page.addHeads(headLine[firstSeasonColumn .. ^1])
  for i, (name, record) in {tr"Domestic": player.domesticSeason,
                            tr"European": player.europeanSeason,
                            tr"International": player.nationalSeason}:
    let columns = lines[i + 1].columns(seasonWeights)
    page.writeLeft(columns[0], " " & name, style(small, softYellow))
    var numbers = record.numbersOf(record.goals)
    if i > 0: numbers[^1] = missing
    page.addNumbers(columns[firstSeasonColumn .. ^1], numbers, cyan)
    page.addRating(columns[^1], record, softYellow)

func pageCount*(view: CareerView): int =
  let count = view.career.len + (if view.hasEmptyPage: 1 else: 0)
  max(1, (count + seasonsPerPage - 1) div seasonsPerPage)

func addSeason(page: var Page; game: Game; player: Player; season: CareerSeason;
               columns: seq[Area]) =
  ## A line of the career. Of seasons before the game began, little is known.
  page.addButton(columns[0], [describeSeason(season.year)], none(int), style(small, cyan),
                 box(darkBlue))
  let club = if season.club.isSome: game.clubs[season.club.get].englishShortName else: tr"Unknown"
  page.writeLeft(columns[1], "  " & club, style(small, silver))
  if season.isArrival:
    let mark = tr("p/x", context = "a player is a part of the price")
    page.writeLeft(columns[2], season.arrival.describeFee(exchangeMark = mark), style(small, gold))
  var numbers = season.record.numbersOf(season.realGoals(player))
  if season.year < game.firstSeason:
    for number in numbers.toOpenArray(2, numbers.high).mitems: number = missing
  page.addNumbers(columns[firstCareerColumn .. ^1], numbers, gold)
  page.addRating(columns[^1], season.record, cyan)

func addTotal(page: var Page; player: Player; career: Career; columns: seq[Area]) =
  page.addButton(columns[0], [tr"Total"], none(int), style(small, black), box(lightGray))
  page.writeLeft(columns[1], "  " & tr"All clubs", style(small, silver))
  page.addNumbers(columns[firstCareerColumn .. ^1],
                  [$career.countGames, $career.countGoals(player)], silver)
  page.addButton(columns[^1], [noRating], none(int), style(small, black), box(darkBlue))

func addCareer(page: var Page; game: Game; player: Player; view: CareerView) =
  ## Some of his seasons, and what he did in all.
  if view.pageCount > 1: page.addPageCount(view.shown, view.pageCount)
  page.addShade(careerArea)
  let lines = careerArea.inside(listMargin).rows(seasonsPerPage + 2)
  page.addHeads(lines[0].columns(careerWeights)[firstCareerColumn .. ^1])
  let first = (view.shown - 1) * seasonsPerPage
  let count = clamp(view.career.len - first, 0, seasonsPerPage)
  for i in 0 ..< count:
    page.addSeason(game, player, view.career[first + i], lines[i + 1].columns(careerWeights))
  page.addTotal(player, view.career, lines[count + 1].columns(careerWeights))

# --- Player skills ---
# The part of a player's page about what he can do.

type
  Label = tuple[text: Text; attribute: Attribute]

const
  skillsArea = area(20, 170, 601, 186)
  skillRows = 11
  skillWeights = [3, 1, 3, 1]
  moodWeights = [3, 1, 2, 2] ## for the last rows at the right, where words need more room
  conditionWeights = [3, 1, 4, 0]
  formRow = 8
  conditionRow = 10
  bestOfBands = [5, 10, 15] ## the best skill of each color but the last one
  bandColors = [paleRed, orange, softYellow, green]
  badSkills = {injuryProneness} ## the less, the better

  # What makes a player, and a goalkeeper, each in the order of the alphabet.
  playerLabels: seq[Label] = @[
    (english"Adaptability", adaptability), (english"Aggression", aggression),
    (english"Creativity", creativity), (english"Determination", determination),
    (english"Dribbling", dribbling), (english"Flair", flair), (english"Heading", heading),
    (english"Influence", influence), (english"Injury proneness", injuryProneness),
    (english"Off the ball", offTheBall), (english"Pace", pace), (english"Passing", passing),
    (english"Positioning", positioning), (english"Set pieces", setPieces),
    (english"Shooting", shooting), (english"Stamina", stamina), (english"Strength", strength),
    (english"Tackling", tackling), (english"Technique", technique)]
  goalkeeperLabels: seq[Label] = @[
    (english"Adaptability", adaptability), (english"Aerial ability", heading),
    (english"Aggression", aggression), (english"Determination", determination),
    (english"Influence", influence), (english"Injury proneness", injuryProneness),
    (english"Passing", passing), (english"Positioning", positioning),
    (english"Rushing Out", pace), (english"Shot stopping", tackling), (english"Stamina", stamina),
    (english"Strength", strength), (english"Technique", technique)]
  unusedByGoalkeepers = [english"Creativity", english"Dribbling", english"Flair",
                         english"Off the ball", english"Set pieces", english"Shooting"]

func addPair(page: var Page; label, value: Area; name, text: string; color = silver;
             valueColor = gold) =
  page.addPanel(label)
  page.writeLeft(label, "  " & name, style(small, color).onShade)
  page.addPanel(value)
  page.writeCentered(value, [text], style(small, valueColor).onShade)

func colorOf(attribute: Attribute; skill: int): PaletteColor =
  ## From red for a poor skill to green for a good one.
  if skill == 0: return gold
  let quality = if attribute in badSkills: mostSkill + 1 - skill else: skill
  bandColors[bestOfBands.countIt(quality > it)]

func addSkills(page: var Page; player: Player; age: int; hasColors: bool) =
  ## The attributes, from the top left to the right.
  let isGoalkeeper = player.positions[goalkeeper] == ownPlace
  let labels = if isGoalkeeper: goalkeeperLabels else: playerLabels
  let lines = skillsArea.rows(skillRows)
  func places(number: int): (Area, Area) =
    let columns = lines[number mod skillRows].columns(skillWeights)
    if number < skillRows: (columns[0], columns[1]) else: (columns[2], columns[3])
  for i, label in labels:
    let (left, right) = places(i)
    let skill = player.skill(label.attribute, age)
    page.addPair(left, right, label.text.tr, if skill == 0: missing else: $skill,
                 valueColor = if hasColors: label.attribute.colorOf(skill) else: gold)
  if isGoalkeeper:
    for i, name in unusedByGoalkeepers:
      let (left, right) = places(labels.len + i)
      page.addPair(left, right, name.tr, missing, paleGray)

func addPlayerSkills*(page: var Page; player: Player; age: int; hidesWorstMood: bool;
                      hasColors = false) =
  ## What he can do at his age, and how he feels. The worst form or morale can have a dash for its
  ## name, as in the original.
  page.addSkills(player, age, hasColors)
  let lines = skillsArea.rows(skillRows)
  for i, (name, text, isWorst) in [
      (tr"Current Form", player.formLevel.describeForm, player.formLevel == 0),
      (tr"Morale", player.moraleLevel.describeMorale, player.morale == 0)]:
    let columns = lines[formRow + i].columns(moodWeights)
    page.addPair(columns[2], columns[3], name, if isWorst and hidesWorstMood: missing else: text)
  let last = lines[conditionRow].columns(conditionWeights)[2]
  page.addPanel(last)
  page.writeCentered(last, [if player.daysInjured != 0: tr"Currently injured"
                            else: tr("Physical condition {condition}%",
                                     condition = player.physicalCondition)],
                     style(small, gold).onShade)

# --- Player ---
# The page of a player.

type
  PlayerTopic* = enum
    ## The parts of the page; only one is shown at a time. The number is that of its button.
    skillsTopic, conditionTopic, contractTopic, transferTopic, careerTopic
  PlayerAction* = enum
    ## What else a person can do with him, as the numbers of the buttons.
    manage = 5, buy, callUp
  PlayerView* = object
    ## What the page shows besides the game itself.
    player*: PlayerId
    topic*: PlayerTopic
    actions*: set[PlayerAction]
    news*: TransferNews ## only known for its topic, as is his career
    career*: CareerView
    hidesWorstMood*: bool
    hasSkillColors*: bool ## see `Preference`

const
  previousTarget* = 50
  nextTarget* = 51
  topicBar = area(10, 65, 621, 31)
  positionsArea = area(10, 100, 621, 31)
  originArea = area(20, 135, 601, 31)
  originMargin = 2
  loanPlace = (x: 5, y: 41)
  loanMargin = 20
  topicTexts: array[PlayerTopic, Text] = [
    english"Playing Skills", english"Condition & Availability", english"Contract Info",
    english"Transfer Info", english"Career History"]

func addHead(page: var Page; game: Game; id: PlayerId) =
  ## His name in the colors of his team, with the number on his shirt.
  template player: untyped = game.players[id]
  template club: untyped = game.clubs[player.playsFor]
  let shirt = club.findShirt(id)
  page.addTitle((if shirt.isSome: $shirt.get & " " else: "") & player.fullName & " (" &
                club.englishShortName & ")", club.homeColors)
  page.addDate(game.weekday, game.today.get)
  if player.isOnLoan:
    let text = tr("On Loan From {club}",
                  club = game.clubs[player.club.get].englishShortName)
    page.addNote(area(loanPlace.x, loanPlace.y, page.lettering.width(text, tiny) + loanMargin, 18),
                 text, background = white)

func listTopics*(player: Player): Slice[PlayerTopic] =
  ## There is less to know of somebody who is only made up.
  skillsTopic .. (if player.isMadeUp: conditionTopic else: careerTopic)

func describe(game: Game; id: PlayerId; action: PlayerAction): seq[string] =
  ## What is on the button for something that can be done with a player.
  case action
  of manage: tr"Manager Options".inRows
  of buy: tr"Buying Options".inRows
  of callUp:
    let nation = game.players[id].nation.get
    @[game.clubs[nation].englishShortName,
      if game.clubs[nation].hasPlayer(id): tr("Withdraw", context = "from a national squad")
      else: tr("Call up", context = "to a national squad")]

func addTopics(page: var Page; game: Game; view: PlayerView) =
  ## The buttons for the parts of the page, and for what can be done with him.
  template player: untyped = game.players[view.player]
  var buttons: seq[BarButton]
  for topic in player.listTopics:
    let isShown = topic == view.topic
    buttons.add barButton(some(ord(topic)), topicTexts[topic].tr.inRows, tiny,
                          if isShown: softYellow else: silver, if isShown: darkGray else: gray)
  for action in view.actions:
    buttons.add barButton(some(ord(action)), game.describe(view.player, action), tiny, silver)
  page.addBar(topicBar, buttons)

func describeCaps(game: Game; player: Player): string =
  ## His country, and what he did for it.
  let nation = game.clubs[player.nation.get].englishShortName
  if player.caps > 0:
    let caps = trCount(player.caps, "{count} cap", "{count} caps")
    let goals = if player.goals == 0: tr("0 gl", context = "goals for his country")
                else: trCount(player.goals, "{count} gl", "{count} gls")
    tr("{country} ({caps}/{goals})", country = nation, caps = caps, goals = goals)
  elif player.callUp == inUnder21Team: tr("{country} Under 21", country = nation)
  elif game.isPlayed(player.nation.get): tr("{country} (no caps)", country = nation)
  else: nation

func addOrigin(page: var Page; game: Game; player: Player) =
  ## Where he plays, how old he is and where he is from.
  page.addButton(positionsArea, [player.spellPositions], none(int), style(large, silver),
                 box(darkestBlue))
  page.addShade(originArea)
  page.writeCentered(originArea.inside(originMargin),
                     [tr("Born {day} (Age {age}). {country}.", day = player.born.shortDate,
                         age = player.age(game.today.get), country = game.describeCaps(player))],
                     style(large, lightCyan))

func playerPage*(lettering: Lettering; game: Game; view: PlayerView): Page =
  ## The whole page.
  template player: untyped = game.players[view.player]
  result = newPage(lettering)
  result.addHead(game, view.player)
  result.addTopics(game, view)
  result.addOrigin(game, player)
  case view.topic
  of skillsTopic:
    result.addPlayerSkills(player, player.age(game.today.get), view.hidesWorstMood,
                           view.hasSkillColors)
  of conditionTopic: result.addFacts(player.listHealth(game.today.get))
  of contractTopic: result.addFacts(player.listContract)
  of transferTopic: result.addFacts(player.listFuture(view.news))
  of careerTopic: result.addCareer(game, player, view.career)
  if view.topic == careerTopic: result.addBottom(previousTarget, nextTarget)
  else:
    result.addDone
    result.addSeasonRecord(player)

# --- Player options ---
# The page with all that can be done about a player.

func describe(option: OwnPlayerOption): string =
  case option
  of listForTransfer: tr"Transfer List"
  of listForLoan: tr"List For Loan"
  of freeTransfer: tr"Free Transfer"
  of setAskingPrice: tr"Asking Price"
  of removeFromList: tr"Remove From List"
  of makeAvailable: tr"Make Available"
  of offerContract: tr"Offer New Contract"
  of withdrawOffer: tr"Withdraw Contract Offer"
  of recallFromLoan: tr"Recall From Loan"
  of sendToReserves: tr"Send To B Team"

func describe(option: OtherPlayerOption; player: Player): string =
  case option
  of approachToBuy:
    if player.transferStatus == released: tr"Approach To Sign" else: tr"Approach To Buy"
  of approachForLoan: tr"Approach To Loan"
  of withdrawBid: tr"Withdraw Offer"
  of adjustBid: tr"Adjust Offer"
  of endLoan: tr"Terminate Loan"
  of addToShortlist: tr"Add To Shortlist"
  of removeFromShortlist: tr"Take Off Shortlist"
  of promote: tr"Promote to A squad"

func playerOptionsPage(lettering: Lettering; game: Game; team: ClubId; id: PlayerId;
                       items: seq[MenuItem]): Page =
  template club: untyped = game.clubs[team]
  result = newPage(lettering)
  result.addTitle(club.englishLongName, club.homeColors)
  result.addSubtitle(game.players[id].fullName)
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  if items.len > 0:
    result.addLargeButtons(items)
    result.opening.start = some(items[0].number)
  result.addDone

func ownPlayerPage*(lettering: Lettering; game: Game; id: PlayerId;
                    options: seq[OwnPlayerOption]): Page =
  ## The page for a player of a club that a person leads. Each button has its option as its number.
  var items: seq[MenuItem]
  for option in options: items.add MenuItem(text: option.describe, number: ord(option))
  playerOptionsPage(lettering, game, game.players[id].club.get, id, items)

func otherPlayerPage*(lettering: Lettering; game: Game; team: ClubId; id: PlayerId;
                      options: seq[OtherPlayerOption]; hasFee: bool): Page =
  ## The same for a player of another club. Without a fee, the team's bid is only an approach.
  var items: seq[MenuItem]
  for option in options:
    let text = if option == withdrawBid and not hasFee: tr"Withdraw Approach"
               else: option.describe(game.players[id])
    items.add MenuItem(text: text, number: ord(option))
  playerOptionsPage(lettering, game, team, id, items)
