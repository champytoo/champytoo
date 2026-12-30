## The pages of players, clubs and managers, for whoever opens them.

import std/[options, sequtils]
import ../../sim/[bugs, games, teams]
import ../../sim/clubs/club_history
import ../../sim/matches/matches
import ../../sim/teams/team_kinds
import ../../ui/[display, languages, page, page_parts, pictures, player]
import ../../world/[bookkeeping, guests, player_facts, record_books, worlds]
import ../doors
import ../managers/manager_pages
import ../matches/match_report
import squad, team_pages
import ../../ui/club_info as pages
from ../../ui/list_pages import Pages

# --- Player ---
# Show the page of a player until the person leaves it.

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
  world.withPlayer(view.player): playerPage(lettering, world.game, view)

proc showPlayer*(pages: TeamPages; player: PlayerId) =
  ## Show his page. With the bugs of the original a mood can lack its name, and a career that fills
  ## its pages has an empty one more.
  let (world, display) = (pages.world, pages.display)
  var view = PlayerView(player: player, hidesWorstMood: namelessMood in pages.kept,
                        hasSkillColors: skillColors in display.settings.preferences,
                        career: CareerView(hasEmptyPage: emptyCareerPage in pages.kept))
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

# --- Club info ---
# The pages about what a club or a country has done.

func readHistory(world: World; club: ClubId): ClubHistory =
  result = ClubHistory(seasons: @[world.readSeason(club)], best: world.readBestSoFar(club))
  for page in world.clubAnnals[club].past: result.seasons.add page.value.toBook
  for id, campaign in world.campaigns:
    if club in campaign.entrants: result.entered.add id
  for book in result.seasons & result.best:
    for names in book.holders:
      for number in [names.first, names.second]: result.names[number] = world.nameOf(number)

proc showClubInfo*(world: World; display: Display; doors: Doors; club: ClubId; kept: set[Bug]) =
  ## Show the pages until the player leaves them. With `changedByLooking` the club notes its records
  ## right now, and does not wait for the end of the day or of the season.
  var topic = recordsAndFinances
  var choice = none(int) # the first one of the topic
  var seasons = Pages(shown: 1)
  while true:
    doors.showPhoto(@(world.game.clubs[club].groundPhotos))
    if changedByLooking in kept and topic == recordsAndFinances and choice.get(0) == 0:
      let news = News()
      world.noteBest(club, news)
      news.show(display)
    let history = world.readHistory(club)
    if choice.isNone: choice = world.game.chooseFirst(club, history, topic)
    seasons.count = world.game.countPages(topic)
    display.show(clubInfoPage(display.lettering, world.game, club, history, seasons, topic,
                              choice, forgetsJuly = forgottenJuly in kept))
    var number = display.ask
    while number == ord(topic) or choice.isSome and number == firstChoiceTarget + choice.get:
      number = display.ask
    if number == doneTarget: return
    elif number <= ord(high(InfoTopic)):
      topic = InfoTopic.clicked(number)
      choice = none(int)
      seasons.shown = 1
    elif number in [laterSeasonsTarget, earlierSeasonsTarget]:
      let step = if number == earlierSeasonsTarget: 1 else: -1
      seasons.shown = display.turnPage(seasons.shown, seasons.count, step)
    elif number != managerTarget: choice = some(number - firstChoiceTarget)

# --- Opened pages ---
# The pages of teams, players and managers, and the reports of matches.

proc showTeam*(pages: TeamPages; team: ClubId) =
  ## Show the page of a team. One that is not in a match now has a full squad meanwhile.
  let world = pages.world
  let club = world.game.clubs[team]
  if club.continent == some(defunct):
    pages.display.tell(Message(heading: club.englishLongName,
                               text: tr"No details are available since they no longer exist!"))
    return
  if club.matchPhase == noMatch: world.fillUpTeam(team)
  try: pages.showSquad(team)
  finally:
    if world.game.clubs[team].matchPhase == noMatch: world.sendGuestsAway(team)

proc showManager*(pages: TeamPages; manager: ManagerId) =
  ## Show what a manager has done.
  let world = pages.world
  pages.display.showManagerCareer(world.game, manager, world.managerNotes[manager],
                                  writesWrongPlaces = wrongPlaceEndings in pages.kept)

proc showReport*(pages: TeamPages; report: MatchReport) =
  ## The page tells of the current match, so another one is in its place meanwhile.
  let world = pages.world
  let current = world.current
  world.current = CurrentMatch(match: report.match, names: report.names)
  try: pages.showMatch("")
  finally: world.current = current
