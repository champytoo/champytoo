## Let a person call up a player for the country that they lead, or put him on its short list.

import std/options
import ../sim/[call_ups, gatherings, shortlists]
import ../ui/[bars, call_up, display]
import national_squads

type CallUpPage = object
  associations: Associations
  player: PlayerId
  subject: Subject
  task: SquadTask ## what the squad is for, when the page was opened

template game(page: CallUpPage): untyped = page.associations.game

template display(page: CallUpPage): untyped = page.associations.display

template team(page: CallUpPage): ClubId = page.subject.team

proc store(page: CallUpPage; others: seq[ClubId] = @[]) =
  page.associations.store(@[page.player], page.team & others)

proc addToSquad(page: CallUpPage) =
  let associations = page.associations
  let club = page.game.players[page.player].club
  if club.isSome: associations.lookAt(club.get)
  let youngTeam = page.game.findYoungTeam(page.team)
  associations.openRandom
  associations.game.callUpByHand(page.player, page.task, youngTeam, associations.random)
  associations.closeRandom
  page.store(if youngTeam.isSome: @[youngTeam.get] else: @[])

proc callUp(page: CallUpPage) =
  let club {.cursor.} = page.game.clubs[page.team]
  case club.answerCallUp(page.task)
  of isTooLate: page.display.tell(page.subject.tellItIsTooLate)
  of squadIsFull:
    page.display.tell(page.subject.tellSquadIsFull(club.squadSize, page.task.mostPlayers))
  of canCallUp:
    if not page.display.confirm(page.subject.askWhetherToCallUp): return
    page.display.tell(page.subject.tellCalledUp)
    page.addToSquad

proc withdraw(page: CallUpPage) =
  if not page.display.confirm(page.subject.askWhetherToWithdraw): return
  page.display.tell(page.subject.tellWithdrawn)
  page.game.withdraw(page.player, page.task)
  page.store

proc putOnShortlist(page: CallUpPage) =
  const importance = 1
  let place = page.game.clubs[page.team].findFreePlace
  if place.isNone:
    page.display.tell(page.subject.tellShortlistIsFull)
    return
  page.display.tell(page.subject.tellShortlisted)
  page.associations.openRandom
  page.game.putOnShortlist(page.team, place.get,
                           ShortlistPlace(player: some(page.player), importance: importance),
                           page.associations.random)
  page.associations.closeRandom
  page.store

proc takeOffShortlist(page: CallUpPage) =
  if not page.display.confirm(page.subject.askWhetherToForget): return
  page.display.tell(page.subject.tellForgotten)
  page.game.dropFromShortlist(page.team, page.player)
  page.store

proc openPage(associations: Associations; id: PlayerId): CallUpPage =
  ## What the page is about, with the next matches of his country as they are now.
  let team = associations.game.players[id].nation.get
  let gathering = associations.game.findGathering(team, associations.fixturesOn)
  let squad = associations.describe(gathering, team) # nothing, if no match is near
  CallUpPage(associations: associations, player: id, task: gathering.task,
             subject: Subject(team: team, squad: if squad == "": "squad" else: squad))

proc showCallUp*(associations: Associations; id: PlayerId) =
  ## Let the person who leads the country of a player call him up, or put him on its short list,
  ## until they leave the page.
  associations.look(@[id])
  var page = associations.openPage(id)
  while true:
    associations.readNames(page.team, @[id])
    page.subject.player = page.game.players[id]
    page.display.show(callUpPage(page.display.lettering, page.game, page.subject,
                                 page.game.clubs[page.team].isInSquad(id),
                                 page.game.isOnShortlist(id, page.team)))
    let number = page.display.ask
    if number == doneTarget: return
    case CallUpAction.clicked(number)
    of callUpNow: page.callUp
    of withdrawFromSquad: page.withdraw
    of addToShortlist: page.putOnShortlist
    of takeOffShortlist: page.takeOffShortlist
