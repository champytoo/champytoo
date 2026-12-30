## What the display has to know of the game that is played, and the pages that it opens by itself.
##
## Whoever owns the game makes a type of their own from this one.

import std/options
import ../sim/[calendar, lists]
import ../ui/[display, messages, notices, page]
import clickables

type ShownGame* = ref object of RootObj

method address*(shown: ShownGame; message: Message; answers: Answers): Letter {.base, gcsafe.} =
  ## The message with the name and the colors of the team or competition behind it, and today's
  ## date.
  message.address(answers)

method today*(shown: ShownGame): Option[Date] {.base, gcsafe.} = none(Date)
  ## None before the game has begun.

method typedNames*(shown: ShownGame): seq[string] {.base, gcsafe.} = @[]
  ## What the players call their managers, which can be their own names.

method isUnattended*(shown: ShownGame): bool {.base, gcsafe.} = false
  ## Does the game go on by itself, as nobody leads a team or all who do are on holiday? Then each
  ## page is left after a moment.

method openClub*(shown: ShownGame; club: ClubId): bool {.base, gcsafe.} = false
  ## Show the page of a club whose name was clicked. False if it has none.

method openPlayer*(shown: ShownGame; player: PlayerId) {.base, gcsafe.} = discard

method openManager*(shown: ShownGame; manager: ManagerId) {.base, gcsafe.} = discard

proc openPage*(shown: ShownGame; target: Target; opened: set[PageKind]) =
  ## Show the page of whoever has their name on a target, if a click opens such pages now.
  if target.club.isSome and clubPages in opened and shown.openClub(target.club.get): return
  if target.player.isSome and playerPages in opened: shown.openPlayer(target.player.get)
  elif target.manager.isSome and managerPages in opened: shown.openManager(target.manager.get)
