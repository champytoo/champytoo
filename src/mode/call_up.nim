## Let a person call up a player for the country that they lead, or put him on its short list.

import std/options
import ../sim/[call_ups, games, gatherings]
import ../ui/[bars, call_up, display]

type
  Association* = ref object of RootObj
    ## What goes on behind the page. As long as the original is there, it does some of this.
  Gathered* = object
    ## The next matches of the country, as they were when the page was opened.
    task*: SquadTask
    squad*: string ## which squad that is, in words

proc fail() {.noreturn.} = raise newException(CatchableError, "there is no association")

method readGame*(association: Association; player: PlayerId): Game {.base, gcsafe.} =
  ## The game as it is now, with this player and his country.
  fail()

method callUp*(association: Association; player: PlayerId; task: SquadTask) {.base, gcsafe.} =
  ## Add him to the squad.
  fail()

method withdraw*(association: Association; player: PlayerId; task: SquadTask) {.base, gcsafe.} =
  ## Take him out of it.
  fail()

method isOnShortlist*(association: Association; player: PlayerId): bool {.base, gcsafe.} =
  ## Has his country him on its short list?
  fail()

method hasShortlistRoom*(association: Association; team: ClubId): bool {.base, gcsafe.} =
  fail()

method putOnShortlist*(association: Association; player: PlayerId) {.base, gcsafe.} =
  fail()

method takeOffShortlist*(association: Association; player: PlayerId) {.base, gcsafe.} =
  fail()

proc callUp(association: Association; display: Display; club: Club; id: PlayerId;
            subject: Subject; task: SquadTask) =
  case club.answerCallUp(task)
  of isTooLate: display.tell(subject.tellItIsTooLate)
  of squadIsFull: display.tell(subject.tellSquadIsFull(club.squadSize, task.mostPlayers))
  of canCallUp:
    if not display.confirm(subject.askWhetherToCallUp): return
    display.tell(subject.tellCalledUp)
    association.callUp(id, task)

proc withdraw(association: Association; display: Display; id: PlayerId; subject: Subject;
              task: SquadTask) =
  if not display.confirm(subject.askWhetherToWithdraw): return
  display.tell(subject.tellWithdrawn)
  association.withdraw(id, task)

proc putOnShortlist(association: Association; display: Display; id: PlayerId; subject: Subject) =
  if association.hasShortlistRoom(subject.team):
    display.tell(subject.tellShortlisted)
    association.putOnShortlist(id)
  else: display.tell(subject.tellShortlistIsFull)

proc takeOffShortlist(association: Association; display: Display; id: PlayerId;
                      subject: Subject) =
  if not display.confirm(subject.askWhetherToForget): return
  display.tell(subject.tellForgotten)
  association.takeOffShortlist(id)

proc showCallUp*(display: Display; association: Association; id: PlayerId; gathered: Gathered) =
  ## Show the page until the person leaves it.
  while true:
    let game = association.readGame(id)
    let player = game.players[id]
    let subject = Subject(player: player, team: player.nation.get, squad: gathered.squad)
    let club = game.clubs[subject.team]
    display.show(callUpPage(display.lettering, game, subject, club.isInSquad(id),
                            association.isOnShortlist(id)))
    let number = display.ask
    if number == doneTarget: return
    case CallUpAction(number)
    of callUpNow: association.callUp(display, club, id, subject, gathered.task)
    of withdrawFromSquad: association.withdraw(display, id, subject, gathered.task)
    of addToShortlist: association.putOnShortlist(display, id, subject)
    of takeOffShortlist: association.takeOffShortlist(display, id, subject)
