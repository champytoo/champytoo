## The pages of teams and people that names on the pages of a world lead to.

import host/[computer, controls]
import play/doors
import play/teams/[opened_pages, team_pages]
import sim/lists
import sim/matches/matches
import world_days
from sim/bugs import pageBugs

const (managerPages, playerPages, clubPages) = (1, 2, 3) ## in the original's counts of open pages

proc whileOpen(screen: Computer; kind: int; showPage: proc () {.gcsafe.}) =
  ## Count a page of this kind until it is left: from the second on no names lead to another one.
  proc count(change: int) =
    var counts = screen.memory.readPageCounts
    counts[kind] = uint8(int(counts[kind]) + change)
    screen.memory.writePageCounts(counts)
  count(1)
  showPage()
  count(-1)

proc openPages*(days: WorldDays; doors: Doors; teamPages: TeamPages) =
  ## Let the names on the world's pages lead to its own pages.
  let doors {.cursor.} = doors
  let teamPages {.cursor.} = teamPages
  let screen {.cursor.} = days.screen
  doors.openSquad = proc (team: ClubId) =
    screen.whileOpen(clubPages, proc () = teamPages.showTeam(team))
  doors.openPlayer = proc (player: PlayerId) =
    screen.whileOpen(playerPages, proc () = teamPages.showPlayer(player, pageBugs))
  doors.openManager = proc (manager: ManagerId) =
    screen.whileOpen(managerPages, proc () = teamPages.showManager(manager, pageBugs))
  doors.openReport = proc (report: MatchReport) = teamPages.showReport(report)
  days.openBy(doors)
