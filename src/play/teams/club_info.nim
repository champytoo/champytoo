## The pages about what a club or a country has done. When somebody opens them, the club looks
## whether it has done better this season than ever before.

import std/options
import ../../sim/clubs/club_history
import ../../ui/[bars, club_info as pages, display, ground_photos]
import ../../world/[news, record_books, worlds]
import ../doors

func readHistory(world: World; club: ClubId): ClubHistory =
  result = ClubHistory(seasons: @[world.readSeason(club)], best: world.readBest(club))
  for page in world.clubAnnals[club].past: result.seasons.add page.toBook
  while result.seasons.len < shownSeasons: # the page has a line for each, if there was one or not
    result.seasons.add emptyPage().toBook
  for id, campaign in world.campaigns:
    if club in campaign.entrants: result.entered.add id
  for book in result.seasons & result.best:
    for names in book.holders:
      for number in [names.first, names.second]: result.names[number] = world.nameOf(number)

proc showClubInfo*(world: World; display: Display; doors: Doors; club: ClubId; forgetsJuly: bool) =
  ## Show the pages until the player leaves them.
  var topic = recordsAndFinances
  var choice = none(int) # the first one of the topic
  while true:
    doors.showPhoto(@(world.game.clubs[club].groundPhotos))
    if topic == recordsAndFinances and choice.get(0) == 0:
      let news = News()
      world.noteBest(club, news)
      news.show(display)
    let history = world.readHistory(club)
    if choice.isNone: choice = world.game.chooseFirst(club, history, topic)
    display.show(clubInfoPage(display.lettering, world.game, club, history, topic, choice,
                              forgetsJuly))
    var number = display.ask
    while number == ord(topic) or choice.isSome and number == firstChoiceTarget + choice.get:
      number = display.ask
    if number == doneTarget: return
    elif number <= ord(high(InfoTopic)):
      topic = InfoTopic.clicked(number)
      choice = none(int)
    elif number != managerTarget: choice = some(number - firstChoiceTarget)
