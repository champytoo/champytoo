## The page on which a person calls up a player for the country that they lead, or puts him on its
## short list.

import std/options
import ../../sim/countries/[call_ups, gatherings, national_squads]
import ../../sim/transfers/shortlists
import ../../ui/[bars, call_up, display, national_squads as squad_words]
import ../../world/bookkeeping
import ../days/everybody

type CallUpPage = object
  people: People
  player: PlayerId
  subject: Subject
  task: SquadTask ## what the squad is for, when the page was opened

template game(page: CallUpPage): untyped = page.people.world.game

template display(page: CallUpPage): untyped = page.people.display

template team(page: CallUpPage): ClubId = page.subject.team

proc callUp(page: CallUpPage) =
  template club: untyped = page.game.clubs[page.team]
  case club.answerCallUp(page.task)
  of isTooLate: page.display.tell(page.subject.tellItIsTooLate)
  of squadIsFull:
    page.display.tell(page.subject.tellSquadIsFull(club.squadSize, page.task.mostPlayers))
  of canCallUp:
    if not page.display.confirm(page.subject.askWhetherToCallUp): return
    page.display.tell(page.subject.tellCalledUp)
    page.game.callUpByHand(page.player, page.task, page.game.findYoungTeam(page.team),
                           page.people.world.random)

proc withdraw(page: CallUpPage) =
  if not page.display.confirm(page.subject.askWhetherToWithdraw): return
  page.display.tell(page.subject.tellWithdrawn)
  page.game.withdraw(page.player, page.task)

proc putOnShortlist(page: CallUpPage) =
  const importance = 1
  let place = page.game.clubs[page.team].findFreePlace
  if place.isNone:
    page.display.tell(page.subject.tellShortlistIsFull)
    return
  page.display.tell(page.subject.tellShortlisted)
  page.game.putOnShortlist(page.team, place.get,
                           ShortlistPlace(player: some(page.player), importance: importance),
                           page.people.world.random)

proc takeOffShortlist(page: CallUpPage) =
  if not page.display.confirm(page.subject.askWhetherToForget): return
  page.display.tell(page.subject.tellForgotten)
  page.game.dropFromShortlist(page.team, page.player)

proc openPage(people: People; id: PlayerId): CallUpPage =
  ## What the page is about, with the next matches of his country as they are now.
  template game: untyped = people.world.game
  let team = game.players[id].nation.get
  let gathering = game.findGathering(team, people.world.fixturesOn)
  CallUpPage(people: people, player: id, task: gathering.task,
             subject: Subject(team: team, squad: game.describe(gathering, team)))

proc letPersonCallUp*(people: People; player: PlayerId) =
  ## Let the person who leads the country of a player call him up, or put him on its short list,
  ## until they leave the page.
  var page = people.openPage(player)
  while true:
    page.subject.player = page.game.players[player]
    page.display.show(callUpPage(page.display.lettering, page.game, page.subject,
                                 page.game.clubs[page.team].isInSquad(player),
                                 page.game.isOnShortlist(player, page.team)))
    let number = page.display.ask
    if number == doneTarget: return
    case CallUpAction.clicked(number)
    of callUpNow: page.callUp
    of withdrawFromSquad: page.withdraw
    of addToShortlist: page.putOnShortlist
    of takeOffShortlist: page.takeOffShortlist
