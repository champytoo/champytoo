## The end of a season by the port's rules, in the place of the original's routine. Each part of it
## is taken over where a saved game can go on.

import std/options
import ../original_saves/[guest_memory, layout]
import computer, market_bridge, original_season_end, processor, stand_ins

const
  reviewAt = 0x46F44'u32
  nextPlayerAt = 0x47244'u32 ## in a loop over all ranks, before it looks for the player
  shareOutAt = 0x47B84'u32
  managersAt = 0x47E55'u32
  clubsAt = 0x47FE5'u32
  plansAt = 0x484C9'u32
  overAt = 0x484F5'u32
  replaceManagerAt* = 0x4BE1C'u32
  showProgressAt = 0x184E4'u32
  stepsShown = (most: 0xA06EE8'u32.listed, count: 0xA06D50'u32.listed) ## of the bar on the page
  steps = 55'i32
  isCloseSeasonAt = 0xA44971'u32.listed

proc review(ending: HostedSeasonEnd; computer: Computer) =
  let memory = computer.memory
  memory.write(stepsShown.most, steps)
  memory.write(stepsShown.count, 0'i32)
  season_end.review(ending)
  memory.write(computer.processor[esp] + rankAt, 0'i16)

proc goOnWithPlayers(ending: HostedSeasonEnd; computer: Computer) =
  ## Go through all players, or through those who are left if the game was saved meanwhile.
  ending.lookAgain
  ending.forgetNames
  let retiring = ending.readRetiring
  let ranking = ending.rankTheRest
  var rank = int(computer.memory.read(computer.processor[esp] + rankAt, int16))
  if retiring.isSome:
    ending.retire(retiring.get)
    ending.goOnAfter(rank, ending.game.players.len)
    inc rank
  ending.develop(ranking, first = rank)

proc goOnWithManagers(ending: HostedSeasonEnd; computer: Computer; first: ManagerId) =
  ending.forgetNames
  ending.registers = computer.processor.readRegisters
  ending.endForManagers(first)
  computer.processor.writeRegisters(ending.registers)
  computer.processor[eip] = clubsAt.listed

proc goOnWithClubs(ending: HostedSeasonEnd; computer: Computer) =
  ## The same for the clubs.
  ending.lookAgain
  let shown = ending.readShown
  if shown.isNone:
    ending.showWork("Updating Teams")
    ending.endForClubs
    return
  let (id, about) = shown.get
  ending.tell(id, about, computer.memory.readPage)
  case about
  of aboutGift: ending.build(id)
  of aboutGround: ending.goOnAfter(id)
  ending.endForClubs(first = ClubId(int(id) + 1))

proc planSquads(computer: Computer) =
  computer.call(planAllSquadsAt, noRegisters)
  computer.memory.write(isCloseSeasonAt, 1'u8)
  computer.call(showProgressAt, {eax: 0, edx: 0})

proc endSeasons*(live: LiveMarket; forgetsPrime, givesOwnSkills: bool) =
  ## Take over from now on.
  let computer = live.computer
  let ending = live.newSeasonEnd(forgetsPrime, givesOwnSkills)
  computer.standInForPart(reviewAt, nextPlayerAt, proc (computer: Computer) =
    ending.review(computer))
  computer.standInForPart(nextPlayerAt, shareOutAt, proc (computer: Computer) =
    ending.goOnWithPlayers(computer))
  computer.standInForPart(shareOutAt, managersAt, proc (computer: Computer) = ending.shareOutAll)
  computer.takeOverAt(managersAt, proc () =
    ending.lookAgain
    ending.showWork("Updating Managers")
    ending.goOnWithManagers(computer, first = ManagerId(0)))
  computer.takeOverAt(nextManagerAt, proc () =
    ending.lookAgain
    ending.goOnWithManagers(computer, first = ManagerId(computer.processor[ebx] and 0xFFFF)))
  computer.standInForPart(clubsAt, plansAt, proc (computer: Computer) =
    ending.goOnWithClubs(computer))
  computer.standInForPart(plansAt, overAt, planSquads)
  computer.standInFor(replaceManagerAt, proc (computer: Computer; registers: Registers): int32 =
    ending.lookAgain
    ending.forgetNames
    ending.letSomebodyCome(ManagerId(registers.readShort(eax)))
    ending.storeRandom)
