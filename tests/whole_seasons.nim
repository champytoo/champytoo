## Whole seasons of a world's competitions beside those of the original, and into the next one: who
## goes up and down, what clubs may pay then, who has won, and what leagues settle on the last day.

import std/options
import host/[computer, hosted_world, processor]
import mode/[competition_office, league_ends]
import original_saves/[addresses, original_memory]
import sim/[days_ahead, football_year]
import sim/games except Player
import world/worlds except Player
import competition_offices, fixture_walks, offices, pairs
from player import doneControl, perform, press
from world/bookkeeping import fixturesOn

const
  betweenSeasons = [(day: 15, listing: 0x46F38'u32), (day: 15, listing: 0x48690'u32),
                    (day: 16, listing: 0x46B38'u32)]
    ## everybody is a year older, the books are closed, and new ones are opened
  (yearEnds, managersBegin) = (0x46F44'u32, 0x47E55'u32) ## all before it is about players
  (plansBegin, plansEnd) = (0x484C9'u32, 0x484F5'u32)
  fewestPages = 8
  spring = 280 ## days until late April
  daysOfNext = 30

proc isLastDay(contest: Contest): bool =
  ## Does the season end today? The morning finds that out.
  template world: untyped = contest.offices.world
  let today = world.game.today.get
  let outlook = Outlook(hasMatches: world.game.hasSeasonMatchLeft(today, world.fixturesOn))
  YearDay(today: today, lastTurn: today).planDay(outlook).endsSeason

proc finishLeagues(contest: Contest) =
  ## What some leagues only settle when everything has been played.
  let (own, second, computer) = (contest.own, contest.second, contest.offices.hosted)
  template finish(country: Country; listing: Address; rule: untyped) =
    if own.game.leagues[country].isPlayed:
      contest.doBoth("the end in " & $country, own = proc () = own.rule(second),
                     hosted = proc () = discard computer.call(listing, noRegisters))
  finish(belgium, 0xB9BD0'u32, finishBelgium)
  finish(netherlands, 0xB7180'u32, finishNetherlands)
  finish(spain, 0xB465C'u32, finishSpain)

proc endSeason(contest: Contest) =
  ## Let days go by until the season ends, with all that its last day decides.
  while true:
    contest.letCompetitionsGoOn
    if contest.isLastDay: break
    contest.playRest
    contest.goTo(contest.offices.world.game.today.get.dayAfter)
  contest.orderTables
  contest.finishLeagues
  contest.compare("the end of the season on " & $contest.offices.world.game.today.get)

proc leavePlayersAlone(computer: Computer) =
  ## Between two seasons, let nobody but managers and clubs be a year older, and no club think about
  ## players. That would take the original half a minute, and competitions know nothing of it.
  proc jump(start, target: Address) =
    computer.onReaching(start, proc (computer: Computer) =
      computer.processor[eip] = target.listed)
  jump(yearEnds, managersBegin)
  jump(plansBegin, plansEnd)

proc beginNextSeason(contest: Contest) =
  ## The hosted game does what is not about competitions between two seasons, and the world takes
  ## that over.
  let (player, computer) = (contest.offices.pages.original, contest.offices.hosted)
  let season = contest.offices.world.game.season
  computer.leavePlayersAlone
  for step in betweenSeasons:
    let listing = step.listing
    contest.goTo(Date(year: season + 1, month: 7, day: step.day))
    let answer = new Answer
    player.answer = answer
    player.perform(proc () =
      answer[] = some(computer.call(listing, noRegisters)))
    while answer[].isNone: player.press(doneControl)
  let next = computer.readWorld
  contest.offices.world[] = next[]

proc playSeason*(path: string; seed: int; led: openArray[string]) =
  ## Compare from the first day of a season on, with people who lead some teams.
  let people = @led
  let contest = newContest(path, seed, prepare = proc (memory: OriginalMemory) =
    memory.employ(people)
    memory.addCaps)
  contest.playDays(spring, compareEach = 40)
  contest.endSeason
  if contest.pagesRead < fewestPages: raise newException(Mismatch, "people were told too little")
  contest.beginNextSeason
  contest.playDays(daysOfNext)
  contest.compare("the next season")
  contest.close
