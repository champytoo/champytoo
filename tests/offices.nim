## An office of the original alone and one of the port's, in the same state of a game.
##
## The original itself follows no rule of the port. But where a test lets the port's own pages or
## rules ask both offices, a mistake in those is in both and stays unseen: another test has to
## compare them with the original's.
##
## Both show their pages in a computer of their own, so that those can be compared too. The second
## computer is nothing but a display: all else that its office does is in its world.

import std/options
import host/[computer, hosted_world, processor]
import pairs
import original_saves/[guest_memory, layout]
import world/differences
import world/worlds except Player
from player import Player, close, computer, perform

const (wastedDrawAt, choiceGoesOnAt) = (0x753C1'u32, 0x753C6'u32)
  ## The original draws a number whenever a team is to be chosen, and does nothing with it. The
  ## port's office does not have to.

type Offices* = object
  pages*: Pair
  world*: World ## of the second office
  luck*: Random ## that the world has had since the beginning

proc newOffices*(path: string; prepare: proc (memory: GuestMemory) = nil): Offices =
  ## Two computers in the state of a snapshot, which `prepare` may change, and its world.
  result.pages = newPair(path, prepare)
  result.world = result.pages.port.computer.readWorld
  result.luck = result.world.random
  result.pages.original.computer.onReaching(wastedDrawAt, proc (computer: Computer) =
    computer.processor[eip] = choiceGoesOnAt.listed)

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
