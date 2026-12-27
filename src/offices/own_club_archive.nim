## The history of clubs, straight from the world.

import ../mode/club_info
import ../sim/club_history
import ../ui/[display, ground_photos]
import ../world/[news, record_books, worlds]
import doors

type OwnClubArchive = ref object of ClubArchive
  world: World
  display: Display
  doors: Doors

proc newClubArchive*(world: World; display: Display; doors: Doors): ClubArchive =
  OwnClubArchive(world: world, display: display, doors: doors)

method choosePhoto(archive: OwnClubArchive; club: ClubId) =
  archive.doors.showPhoto(@(archive.world.game.clubs[club].groundPhotos))

method noteBest(archive: OwnClubArchive; club: ClubId) =
  let news = News()
  archive.world.noteBest(club, news)
  news.show(archive.display)

method readGame(archive: OwnClubArchive): Game = archive.world.game

method openHistory(archive: OwnClubArchive; club: ClubId) = discard # it is always open

method readHistory(archive: OwnClubArchive; club: ClubId): ClubHistory =
  let world = archive.world
  result = ClubHistory(seasons: @[world.readSeason(club)], best: world.readBest(club))
  for page in world.clubAnnals[club].past: result.seasons.add page.toBook
  while result.seasons.len < shownSeasons: # the page has a line for each, if there was one or not
    result.seasons.add emptyPage().toBook
  for id, campaign in world.campaigns:
    if club in campaign.entrants: result.entered.add id
  for book in result.seasons & result.best:
    for names in book.holders:
      for number in [names.first, names.second]: result.names[number] = world.nameOf(number)
