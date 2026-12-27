## An office that asks the original's memory and one of the port's, in the same state of a game.
##
## Both show their pages in a computer of their own, so that those can be compared too. The second
## computer is nothing but a display: all else that its office does is in its world.

import std/options
import host/[computer, guest_memory, hosted_world, processor]
import pairs, states
import world/differences
import world/worlds except Player
from player import Player, close, computer, perform

const
  randomNumber = 0x1E3C8'u32
  wastedRange = 5
    ## The original draws a number below this whenever a team is chosen, and does nothing with it.
    ## The port's office does not have to. By itself the original also draws such numbers for good
    ## reasons.

type Offices* = object
  pages*: Pair
  world*: World ## of the second office
  luck*: Random ## that the world has had since the beginning

proc newOffices*(path: string; prepare: proc (memory: GuestMemory) = nil;
                 hosted = portToCompare): Offices =
  ## Two computers in the state of a snapshot, which `prepare` may change, and its world. The first
  ## one follows the port's rules too, if it is not to be the original alone. A mistake in rules
  ## that both follow stays unseen.
  result.pages = Pair(original: restoreFrom(path, hosted),
                      port: restoreFrom(path, portToCompare))
  if prepare != nil:
    for player in [result.pages.original, result.pages.port]: prepare(player.computer.memory)
  result.world = result.pages.port.computer.readWorld
  result.luck = result.world.random
  if hosted.showsOwnPages:
    result.pages.original.computer.onReaching(randomNumber, proc (computer: Computer) =
      if computer.processor[eax] == wastedRange: computer.returnFromRoutine)

proc hosted*(offices: Offices): Computer = offices.pages.original.computer
  ## Where the game of the first office is.

proc screen*(offices: Offices): Computer = offices.pages.port.computer
  ## Where the second office shows its pages.

proc begin(player: Player; work: proc () {.gcsafe.}) =
  let answer = new Answer
  player.answer = answer
  player.perform(proc () =
    work()
    answer[] = some(0'i32))

proc doBoth*(offices: Offices; where: string; hosted, own: proc () {.gcsafe.}):
             Answer {.discardable.} =
  ## Let each office do something, up to where its page waits for the player, and compare the pages.
  let (first, second) = (offices.pages.original, offices.pages.port)
  offices.pages.act(where, proc (player: Player) =
    if player == first: first.begin(hosted) else: second.begin(own))

proc findDifference*(offices: Offices; luck: Random): string =
  ## What is not the same in the two games now, if the world should have this luck. That of the
  ## first game also chooses its photos.
  let hosted = offices.hosted.readWorld
  hosted.random = luck
  findDifference(hosted, offices.world)

proc findDifference*(offices: Offices): string = offices.findDifference(offices.luck)
  ## The same after rules that need no luck.

proc close*(offices: Offices) = offices.pages.close
