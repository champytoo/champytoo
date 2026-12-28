## What the display has to know of a world, and the pages that it opens when somebody clicks a name.

import std/options
import ../app/[desk, photos, window_display]
import ../sim/[bugs, games, matches, teams]
import ../ui/[display, letters, page, senders]
from ../world/worlds import World
import doors, own_backstage, team_pages

type OwnDesk* = ref object of Desk
  world: World
  doors: Doors
  isInMenu*: bool ## the front menu is open, so nobody misses a manager yet

func newDesk*(world: World; doors: Doors): OwnDesk = OwnDesk(world: world, doors: doors)

method address(desk: OwnDesk; message: Message; answers: Answers): Letter =
  let game {.cursor.} = desk.world.game
  let sender = if not message.hasSender: none(Sender)
               elif message.competition.isSome:
                 some(game.competitions[message.competition.get].senderOf)
               else: some(game.clubs[message.team].senderOf)
  result = message.address(answers, sender)
  (result.weekday, result.today) = (game.weekday, game.today)

method today(desk: OwnDesk): Option[Date] = desk.world.game.today

method isUnattended(desk: OwnDesk): bool =
  let game {.cursor.} = desk.world.game
  not game.isBeingSetUp and not desk.isInMenu and not game.hasLeader

method openClub(desk: OwnDesk; club: ClubId): bool =
  desk.doors.openSquad(club)
  true

method openPlayer(desk: OwnDesk; player: PlayerId) = desk.doors.openPlayer(player)

method openManager(desk: OwnDesk; manager: ManagerId) = desk.doors.openManager(manager)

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

proc connect*(doors: Doors; display: WindowDisplay; backstage: OwnBackstage;
              kept: set[Bug] = {}) =
  ## Let the doors lead to the pages of teams and of people in the window, with the bugs to be kept.
  let photos = display.photos
  doors.untilBack = proc (action: proc () {.gcsafe.}) = display.untilBack(action)
  doors.leadBack(display)
  doors.openSquad = proc (team: ClubId) =
    display.whileOpen(clubPages, proc () = backstage.showTeam(team))
  doors.openPlayer = proc (player: PlayerId) =
    display.whileOpen(playerPages, proc () = backstage.showPlayer(player, kept))
  doors.openManager = proc (manager: ManagerId) =
    display.whileOpen(managerPages, proc () = backstage.showManager(manager, kept))
  doors.openReport = proc (report: MatchReport) = display.visit: backstage.showReport(report)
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
