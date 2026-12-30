## The game that a display shows, taken from a world: what the display has to know of it, and the
## pages that it opens when somebody clicks a name.

import std/options
import ../app/[photos, shown_game, window_display]
import ../sim/[games, teams]
import ../sim/matches/matches
import ../ui/[display, messages, names, notices, page]
import teams/[opened_pages, team_pages]
import doors
from ../world/worlds import World

type ShownWorld* = ref object of ShownGame
  world: World
  doors: Doors
  isInMenu*: bool ## the front menu is open, so nobody misses a manager yet

func newShownWorld*(world: World; doors: Doors): ShownWorld = ShownWorld(world: world, doors: doors)

method address(shown: ShownWorld; message: Message; answers: Answers): Letter =
  let game {.cursor.} = shown.world.game
  let sender = if not message.hasSender: none(Sender)
               elif message.competition.isSome:
                 some(game.competitions[message.competition.get].senderOf)
               else: some(game.clubs[message.team].senderOf)
  result = message.address(answers, sender)
  (result.weekday, result.today) = (game.weekday, game.today)

method today(shown: ShownWorld): Option[Date] = shown.world.game.today

method typedNames(shown: ShownWorld): seq[string] =
  result = @[]
  let game {.cursor.} = shown.world.game
  for human in game.humans.items: result.add game.managers[human.manager].fullName

method isUnattended(shown: ShownWorld): bool =
  let game {.cursor.} = shown.world.game
  not game.isBeingSetUp and not shown.isInMenu and not game.hasLeader

method openClub(shown: ShownWorld; club: ClubId): bool =
  ## What stands for a club, such as `Free Transfer`, has no page, and neither has a former one.
  result = shown.world.game.isReal(club)
  if result: shown.doors.openSquad(club)

method openPlayer(shown: ShownWorld; player: PlayerId) = shown.doors.openPlayer(player)

method openManager(shown: ShownWorld; manager: ManagerId) = shown.doors.openManager(manager)

proc choose(photos: Photos; files: seq[string]) =
  ## Take the first of them that there is.
  for file in files:
    photos.choose(Photo(file: file))
    if photos.current == file: return

proc leadBack(doors: Doors; display: WindowDisplay) =
  ## Let the player go one step back from the pages behind these doors, which the player opens. For
  ## those of teams and people `whileOpen` does it.
  let before = doors[]
  doors.openClubInfo = proc (club: ClubId) = display.visit: before.openClubInfo(club)
  doors.openFixtures = proc (team: ClubId) = display.visit: before.openFixtures(team)
  doors.openCompetition = proc (competition: CompetitionId) =
    display.visit: before.openCompetition(competition)
  doors.openTable = proc (competition: CompetitionId; team: Option[ClubId]) =
    display.visit: before.openTable(competition, team)
  doors.openSearch = proc (team: ClubId; isShortlist: bool) =
    display.visit: before.openSearch(team, isShortlist)

proc connect*(doors: Doors; display: WindowDisplay; pages: TeamPages) =
  ## Let the doors lead to the pages of teams and of people in the window.
  let photos = display.photos
  doors.untilBack = proc (action: proc () {.gcsafe.}) = display.untilBack(action)
  doors.leadBack(display)
  doors.openSquad = proc (team: ClubId) =
    display.whileOpen(clubPages, proc () = pages.showTeam(team))
  doors.openPlayer = proc (player: PlayerId) =
    display.whileOpen(playerPages, proc () = pages.showPlayer(player))
  doors.openManager = proc (manager: ManagerId) =
    display.whileOpen(managerPages, proc () = pages.showManager(manager))
  doors.openReport = proc (report: MatchReport) = display.visit: pages.showReport(report)
  doors.showPhoto = proc (files: seq[string]) = photos.choose(files)
  proc showOnPhoto(files: seq[string]; page: ShowPage) =
    let before = photos.current
    photos.choose(files)
    try: page()
    finally: photos.current = before
  doors.showOnPhoto = showOnPhoto
  doors.playOnPhoto = proc (files: seq[string]; match: ShowPage) =
    let wereFixed = photos.areFixed
    showOnPhoto(files, proc () =
      photos.areFixed = true
      try: match()
      finally: photos.areFixed = wereFixed)
