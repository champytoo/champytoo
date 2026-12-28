## Show the page of a player until the person leaves it.

import std/[options, sequtils]
import ../mode/team_choice
import ../sim/[bugs, games, team_kinds, teams]
import ../ui/[bars, display, page, player]
import ../world/[guests, player_facts]
import ../world/worlds except Desk
import doors, own_backstage

func listActions(game: Game; player: Player): set[PlayerAction] =
  ## What can be done with him. His own club only deals with him while it is not in a match.
  if player.isMadeUp: return
  let club = player.club.get
  result = {}
  if game.isLedByHuman(club) and game.clubs[club].matchPhase == noMatch: result.incl manage
  if toSeq(game.clubs.ids).anyIt(it != club and not game.isNational(it) and game.isLedByHuman(it)):
    result.incl buy
  if game.isLedByHuman(player.nation.get): result.incl callUp

proc chooseTopic(world: World; view: var PlayerView; topic: PlayerTopic) =
  view.topic = topic
  if topic == careerTopic:
    view.career.career = world.readCareer(view.player)
    view.career.shown = 1

proc askForButton(display: Display; view: PlayerView): int =
  ## Wait for a button that leads to something else than what is shown.
  while true:
    result = display.ask(ignored = some(ord(view.topic)))
    let isPastEnd = result == previousTarget and view.career.shown == 1 or
      result == nextTarget and view.career.shown == view.career.pageCount
    if not isPastEnd: return

proc bid(backstage: OwnBackstage; player: PlayerId) =
  ## Let another club that a person leads make an offer for a player.
  let game {.cursor.} = backstage.world.game
  let request = TeamRequest(kind: humanTeams, limit: onlyClubs, excluded: game.players[player].club)
  let choice = backstage.display.chooseTeam(game, request)
  if choice.team.isSome: backstage.doors.decideAboutOther(player, choice.team.get)

proc start(backstage: OwnBackstage; action: PlayerAction; player: PlayerId) =
  ## Let a person do something with a player.
  case action
  of manage: backstage.doors.decideAboutOwn(player)
  of buy: backstage.bid(player)
  of callUp: backstage.doors.callUp(player)

proc draw(world: World; lettering: Lettering; view: PlayerView): Page =
  ## His page, even if he is only made up and in no list.
  if not world.isGuest(view.player): return playerPage(lettering, world.game, view)
  var game = world.game
  world.seatPlayer(game, view.player)
  playerPage(lettering, game, view)

proc showPlayer*(backstage: OwnBackstage; player: PlayerId; kept: set[Bug] = {}) =
  ## Show his page, with the bugs to be kept: a mood can lack its name, and a career that fills its
  ## pages have an empty one more.
  let (world, display) = (backstage.world, backstage.display)
  var view = PlayerView(player: player, hidesWorstMood: namelessMood in kept,
                        career: CareerView(hasEmptyPage: emptyCareerPage in kept))
  while true:
    view.actions = world.game.listActions(world.readPlayer(player))
    if backstage.doors.isDealing: view.actions = view.actions * {callUp} # one deal at a time
    if view.topic == transferTopic:
      view.news = world.readTransferNews(player, backstage.overflowsDemands)
    display.show(world.draw(display.lettering, view))
    let number = display.askForButton(view)
    case number
    of doneTarget: return
    of previousTarget: dec view.career.shown
    of nextTarget: inc view.career.shown
    of ord(manage) .. ord(callUp): backstage.start(PlayerAction.clicked(number), player)
    else: world.chooseTopic(view, PlayerTopic.clicked(number))
