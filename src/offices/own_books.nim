## The last day of a season for the books of a world.

import ../mode/[closing_books, manager_tables]
import ../ui/display
import ../world/[bookkeeping, european_ratings, news, record_books, season_awards, worlds]
import doors

type OwnBooks = ref object of BookOffice
  world: World
  doors: Doors

method count(office: OwnBooks; chapter: Chapter): int =
  case chapter
  of ofPlayers: office.world.game.players.len
  of ofClubs: office.world.game.clubs.len
  of ofAll: 1

method remember(office: OwnBooks; bookmark: Bookmark) = discard
  ## Nobody can save the game before all books are closed.

method showProgress(office: OwnBooks; done, count: int) = discard ## It takes no time worth telling.

method closePlayer(office: OwnBooks; player: PlayerId) =
  office.world.playerAnnals[player].career = office.world.careerNow(player)

method closeClub(office: OwnBooks; club: ClubId) =
  let news = News()
  office.world.noteBest(club, news)
  news.show(office.display)
  office.world.closeSeason(club)

method closeAwards(office: OwnBooks) = office.world.forgetOldAwards

method closeHallOfFame(office: OwnBooks) =
  office.doors.enterHallOfFame(office.world.game.listPeople)

method closeEurope(office: OwnBooks) = office.world.closeEuropeanSeason

method countSeason(office: OwnBooks) = inc office.world.game.seasonsBegun

proc closeBooks*(world: World; display: Display; doors: Doors) =
  ## Let all that was counted this season become the past.
  OwnBooks(world: world, display: display, doors: doors).closeBooks
