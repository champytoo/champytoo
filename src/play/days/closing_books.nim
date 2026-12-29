## The last day of a season for the books of a world: what players and clubs have done goes to their
## pasts, and this season is empty again.

import ../../ui/[display, languages, notices]
import ../../world/[bookkeeping, european_ratings, news, record_books, season_awards, worlds]
import ../managers/manager_tables
import ../doors

proc closeBook(world: World; club: ClubId; display: Display) =
  ## Look for records, and put the season to the other ones of a club.
  let news = News()
  world.noteBest(club, news)
  news.show(display)
  world.closeSeason(club)

proc closeBooks*(world: World; display: Display; doors: Doors) =
  ## Let all that was counted this season become the past.
  display.showBusy(Message(heading: gameName, text: tr"Updating (pre-season)", isLine: true),
                   noticeableTime)
  for player in world.game.players.ids:
    world.playerAnnals[player].career = world.careerNow(player)
  for club in world.game.clubs.ids: world.closeBook(club, display)
  world.forgetOldAwards
  doors.enterHallOfFame(world.game.listPeople)
  world.closeEuropeanSeason
  inc world.game.seasonsBegun
