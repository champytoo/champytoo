## Show the page of a player until the person leaves it.

import std/[options, sequtils]
import ../../sim/[bugs, games, teams]
import ../../sim/teams/team_kinds
import ../../ui/[bars, display, page, player]
import ../../world/[guests, player_facts, worlds]
import ../doors
import team_choice, team_pages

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

proc bid(pages: TeamPages; player: PlayerId) =
  ## Let another club that a person leads make an offer for a player.
  let game {.cursor.} = pages.world.game
  let request = TeamRequest(kind: humanTeams, limit: onlyClubs, excluded: game.players[player].club)
  let choice = pages.display.chooseTeam(game, request)
  if choice.team.isSome: pages.doors.decideAboutOther(player, choice.team.get)

proc start(pages: TeamPages; action: PlayerAction; player: PlayerId) =
  ## Let a person do something with a player.
  case action
  of manage: pages.doors.decideAboutOwn(player)
  of buy: pages.bid(player)
  of callUp: pages.doors.callUp(player)

proc draw(world: World; lettering: Lettering; view: PlayerView): Page =
  ## His page, even if he is only made up and in no list.
  if not world.isGuest(view.player): return playerPage(lettering, world.game, view)
  var game = world.game
  world.seatPlayer(game, view.player)
  playerPage(lettering, game, view)

proc showPlayer*(pages: TeamPages; player: PlayerId; kept: set[Bug] = {}) =
  ## Show his page, with the bugs to be kept: a mood can lack its name, and a career that fills its
  ## pages have an empty one more.
  let (world, display) = (pages.world, pages.display)
  var view = PlayerView(player: player, hidesWorstMood: namelessMood in kept,
                        hasSkillColors: skillColors in display.preferences,
                        career: CareerView(hasEmptyPage: emptyCareerPage in kept))
  while true:
    view.actions = world.game.listActions(world.readPlayer(player))
    if pages.doors.isDealing: view.actions = view.actions * {callUp} # one deal at a time
    if view.topic == transferTopic:
      view.news = world.readTransferNews(player, pages.kept)
    display.show(world.draw(display.lettering, view))
    let number = display.askForButton(view)
    case number
    of doneTarget: return
    of previousTarget: dec view.career.shown
    of nextTarget: inc view.career.shown
    of ord(manage) .. ord(callUp): pages.start(PlayerAction.clicked(number), player)
    else: world.chooseTopic(view, PlayerTopic.clicked(number))
