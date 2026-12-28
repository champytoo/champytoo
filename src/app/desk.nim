## What the display has to know of the game that is played, and the pages that it opens by itself.
##
## Whoever owns the game makes a desk of their own from this one.

import std/options
import ../sim/[calendar, lists]
import ../ui/[display, letters, page, senders]
import clickables

type Desk* = ref object of RootObj

method address*(desk: Desk; message: Message; answers: Answers): Letter {.base, gcsafe.} =
  ## The message with the name and the colors of the team or competition behind it, and today's
  ## date.
  message.address(answers)

method today*(desk: Desk): Option[Date] {.base, gcsafe.} = none(Date)
  ## None before the game has begun.

method isUnattended*(desk: Desk): bool {.base, gcsafe.} = false
  ## Does the game go on by itself, as nobody leads a team or all who do are on holiday? Then each
  ## page is left after a moment.

method openClub*(desk: Desk; club: ClubId): bool {.base, gcsafe.} = false
  ## Show the page of a club whose name was clicked. False if it has none.

method openPlayer*(desk: Desk; player: PlayerId) {.base, gcsafe.} = discard

method openManager*(desk: Desk; manager: ManagerId) {.base, gcsafe.} = discard

proc openPage*(desk: Desk; target: Target; opened: set[PageKind]) =
  ## Show the page of whoever has their name on a target, if a click opens such pages now.
  if target.club.isSome and clubPages in opened and desk.openClub(target.club.get): return
  if target.player.isSome and playerPages in opened: desk.openPlayer(target.player.get)
  elif target.manager.isSome and managerPages in opened: desk.openManager(target.manager.get)
