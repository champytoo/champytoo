## The search for players and the shortlists of a world, against those in the original. The page
## of a club is left out, as the original takes new random numbers from the clock for it.

import std/[options, os]
import host/[live_players, processor]
import play/[doors, person_doors]
import play/days/everybody
import play/teams/[opened_pages, team_pages]
import play/transfers/scouting
import original_saves/original_memory
import sim/transfers/search_criteria
import known_runs, pairs, search_walks, states, suites, world_days

const
  showSearchAt = 0x903C0'u32 ## of the team in `eax`; with 1 in `edx`, its shortlist
  laterMonth = seasonFolder / "1997-10"
  monthsLater = seasonFolder / "1998-03"

proc varyPlayers(memory: OriginalMemory) =
  ## Let some have no price, whose worth then depends on who asks, and let some be for loan.
  memory.waitForPlayer
  for number in 0 ..< memory.countPlayers:
    let id = PlayerId(number)
    var player = memory.readPlayer(id)
    if number mod 3 == 0: player.askingPrice = 0
    if number mod 4 == 1: player.transferStatus = forLoan
    memory.writePlayer(id, player)

type Looking = object
  ## Somebody who looks for players in both games.
  days: WorldDays
  doors: Doors

proc newLooking(path: string; prepare: proc (memory: OriginalMemory) = waitForPlayer): Looking =
  let days = newWorldDays(path, prepare)
  let (doors, people) = (newDoors(), newPeople(days.world, days.display, pageBugs))
  doors.connect(people, LastSearch(), keepsWrongAges = true)
  let teamPages = days.world.newTeamPages(days.display, doors)
  doors.openSquad = proc (team: ClubId) = teamPages.showTeam(team)
  doors.openPlayer = proc (player: PlayerId) = teamPages.showPlayer(player)
  days.openBy(doors)
  Looking(days: days, doors: doors)

proc look(looking: Looking; where: string; walk: proc (pages: Pair); team = search_walks.arsenal;
          isShortlist = false) =
  ## Open the page of a team, go through it and leave it.
  looking.days.comparePage(where, showSearchAt,
                           proc () = looking.doors.openSearch(ClubId(team), isShortlist),
                           @[(eax, team), (edx, ord(isShortlist))], walk)

suite "the search for players of a world":
  comparedTest "finds the same players for each answer":
    let looking = newLooking(matchDay.makePath, varyPlayers)
    looking.look("answers", proc (pages: Pair) = pages.tryAnswers(statusQuestion .. orderQuestion))
    looking.days.close

  comparedTest "finds the same by words, scouts and skills, and knows the last search":
    let looking = newLooking(matchDay.makePath)
    for words in ["ar", "A.SH", "adams t", "wright,i", "ian wr"]:
      looking.look("words", proc (pages: Pair) = pages.tryWords(words))
    looking.look("scouts", tryScouts)
    looking.look("ways", tryWays)
    looking.look("skills", trySkills)
    looking.look("skills again", trySkillsAgain)
    looking.days.close

  comparedTest "is the same for a national team and for the shortlist":
    let looking = newLooking(matchDay.makePath, fillShortlist)
    let england = looking.days.world.game.specialNations[theEnglish].get
    looking.look("England", proc (pages: Pair) = pages.tryPlaces("England"), team = int(england))
    looking.look("shortlist", tryShortlist, isShortlist = true)
    looking.days.close

  comparedTest "is the same later in the season":
    for month in [laterMonth, monthsLater]:
      if not fileExists(month): skip()
      else:
        let looking = newLooking(month)
        looking.look("later", proc (pages: Pair) = pages.tryAnswers(placeQuestion .. orderQuestion))
        looking.days.close
