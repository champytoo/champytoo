## The pages about what clubs and countries have done, from a world against the original's.
##
## When a person opens them, the original writes the news of new records over a page that is half
## finished. The port has a page for each, so both read that news first here.

import std/[options, os, strutils]
import busy_clubs, competition_visits, fixture_walks, known_runs, pairs, player, quiet_display,
       states, suites, world_days
import host/[computer, hosted_world, processor]
import play/doors
import play/teams/opened_pages
import original_saves/[game_reader, original_memory]
import sim/clubs/[club_history, club_records]
import ui/[club_info, lettering, records]
import sim/games except Player
from walks import brentford

const
  clubInfoAt = 0x79174'u32
  arsenalClub = ClubId(592)
  juventus = ClubId(1159) ## of a league that is not played
  nobodysClub = ClubId(3)
  step = 47 ## for not looking at all clubs

proc lookAround(pages: Pair; where: string) =
  ## Press every button of every topic.
  for topic in [competitionTopic, attendanceTopic, resultTopic, playerTopic, transferTopic,
                recordsAndFinances]:
    pages.press(ord(topic), where & ", " & $topic)
    for number in pages.port.controlNumbers:
      if number in firstChoiceTarget ..< managerTarget:
        pages.press(number, where & ", " & $topic & ", " & $number)

proc open(visit: Visit; club: ClubId; look: proc (pages: Pair; where: string)) =
  ## Look at what a club has done.
  let (days, doors, where) = (visit.days, visit.doors, "club " & $club)
  days.comparePage(where, clubInfoAt,
                   proc () = days.world.showClubInfo(days.display, doors, club, forgetsJuly = true),
                   @[(eax, int(club))], proc (pages: Pair) = pages.look(where))

proc readFirstGame(): Game =
  let player = restore(mainMenu)
  result = player.computer.memory.readGame
  player.close

proc letLeadLater(memory: OriginalMemory) =
  ## Let a person lead Arsenal when there have been some seasons.
  memory.passSeasons
  memory.employ("Arsenal")

proc openBusy(club: ClubId) =
  ## Look at a club in whose past much has happened.
  let visit = newVisit(severalManagers.makePath,
                       proc (memory: OriginalMemory) = memory.keepBusy(club))
  visit.days.giveLongPast(club)
  discard visit.days.noteBest(club)
  visit.open(club, lookAround)
  visit.days.close

suite "the pages of a world about what clubs have done":
  comparedTest "are the original's during a season and after it":
    for month in ["1997-08", "1998-05", "1998-08"]:
      let visit = newVisit(seasonFolder / month)
      for club in [arsenalClub, brentford, juventus, ClubId(720), ClubId(120)]:
        visit.open(club, lookAround)
      visit.days.close

  comparedTest "are the original's when much has happened":
    for club in [arsenalClub, juventus, nobodysClub]: openBusy(club)
    openBusy(readFirstGame().leagues[england].nations[0])

  comparedTest "are the original's for somebody who leads the club and has heard of its records":
    let visit = newVisit(seasonFolder / "1998-05", letLeadLater)
    check visit.days.noteBest(arsenalClub) > 0
    visit.open(arsenalClub, lookAround)
    visit.days.close

  test "tell first what is better than ever, but only who leads the club":
    for (month, tells) in {"1997-08": false, "1998-05": true}:
      let player = restoreFrom(seasonFolder / month, originalOnly)
      letLeadLater(player.computer.memory)
      let world = player.computer.readWorld
      let display = newQuietDisplay(readGameFonts().measure, isRead = true)
      player.close
      proc countPages(club: ClubId): int =
        let before = display.count
        world.showClubInfo(display, newDoors(), club, forgetsJuly = true)
        display.count - before
      check countPages(brentford) == 1
      check (countPages(arsenalClub) > 1) == tells
      check countPages(arsenalClub) == 1 # as they are no news any more

  comparedTest "have the photo of each ground":
    let visit = newVisit(mainMenu.makePath)
    for number in countup(0, visit.game.clubs.len - 1, step):
      visit.open(ClubId(number), proc (pages: Pair; where: string) = discard)
    visit.days.close

  test "give a win in the July after the season the right year":
    let game = readFirstGame()
    let win = ScoreRecord(occasion: Occasion(day: 12, month: 7, season: 1997), goalsFor: 3)
    for (forgetsJuly, year) in [(false, "98"), (true, "97")]:
      let text = game.describeRecord(arsenalClub, ClubHistory(), SeasonBook(biggestWin: win),
                                     highestWin, ofAllSeasons, forgetsJuly)
      check text.get.occasion.endsWith("Jul " & year)
