## Show the page of a player until the person leaves it.

import std/[options, sequtils]
import ../sim/[games, teams]
import ../ui/[bars, display, player]
import backstage

func listActions(game: Game; player: Player): set[PlayerAction] =
  ## What can be done with him. His own club only deals with him while it is not in a match.
  if player.isMadeUp: return
  let club = player.club.get
  result = {}
  if game.isLedByHuman(club) and game.clubs[club].matchPhase == noMatch: result.incl manage
  if toSeq(game.clubs.ids).anyIt(it != club and not game.isNational(it) and game.isLedByHuman(it)):
    result.incl buy
  if game.isLedByHuman(player.nation.get): result.incl callUp

proc chooseTopic(backstage: Backstage; view: var PlayerView; topic: PlayerTopic) =
  view.topic = topic
  if topic == careerTopic:
    view.career.career = backstage.readCareer(view.player)
    view.career.shown = 1

proc askForButton(display: Display; view: PlayerView): int =
  ## Wait for a button that leads to something else than what is shown.
  while true:
    result = display.ask(ignored = some(ord(view.topic)))
    let isPastEnd = result == previousTarget and view.career.shown == 1 or
      result == nextTarget and view.career.shown == view.career.pageCount
    if not isPastEnd: return

proc showPlayer*(display: Display; backstage: Backstage; player: PlayerId;
                 hidesWorstMood, hasEmptyPage: bool) =
  ## Show his page. As in the original, a mood can lack its name, and a career that fills its pages
  ## have an empty one more.
  var view = PlayerView(player: player, hidesWorstMood: hidesWorstMood,
                        career: CareerView(hasEmptyPage: hasEmptyPage))
  while true:
    let game = backstage.readGame(player)
    view.actions = game.listActions(game.players[player])
    if not backstage.canDeal: view.actions = view.actions * {callUp}
    if view.topic == transferTopic: view.news = backstage.readTransferNews(player)
    display.show(playerPage(display.lettering, game, view))
    let number = display.askForButton(view)
    case number
    of doneTarget: return
    of previousTarget: dec view.career.shown
    of nextTarget: inc view.career.shown
    of ord(manage) .. ord(callUp): backstage.open(PlayerAction.clicked(number), player)
    else: backstage.chooseTopic(view, PlayerTopic.clicked(number))
