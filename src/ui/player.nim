## The page of a player.

import std/options
import ../sim/[games, teams]
import ../sim/teams/[availability, squads]
import bars, languages, names, page, player_facts, player_records, player_skills, position_names,
       wording
export CareerView, pageCount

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
