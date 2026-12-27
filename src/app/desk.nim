## What the display has to know of the game that is played, and the pages that it opens by itself.
##
## Whoever owns the game makes a desk of their own from this one.

import std/options
import ../sim/[calendar, lists]
import ../ui/[display, letters, page]

type Desk* = ref object of RootObj

method address*(desk: Desk; message: Message; answers: Answers): Letter {.base, gcsafe.} =
  ## The message with the name and the colors of the team or competition behind it, and today's
  ## date.
  Letter(heading: message.heading, title: message.title, text: message.text, isLine: message.isLine,
         colors: message.colors.get(titleColors), answers: answers)

method today*(desk: Desk): Option[Date] {.base, gcsafe.} = none(Date)
  ## None before the game has begun.

method isUnattended*(desk: Desk): bool {.base, gcsafe.} = false
  ## Does the game go on by itself, as nobody leads a team or all who do are on holiday? Then each
  ## page is left after a moment.

method openClub*(desk: Desk; club: ClubId): bool {.base, gcsafe.} = false
  ## Show the page of a club whose name was clicked. False if it has none.

method openPlayer*(desk: Desk; player: PlayerId) {.base, gcsafe.} = discard

method openManager*(desk: Desk; manager: ManagerId) {.base, gcsafe.} = discard
