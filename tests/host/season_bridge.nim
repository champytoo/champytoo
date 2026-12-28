## The end of a season by the port's rules, in the place of the original's routine, part by part.

import original_saves/[addresses, original_memory]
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

proc developPlayers(ending: HostedSeasonEnd) =
  ending.lookAgain
  ending.forgetNames
  ending.developAll

proc endManagers(ending: HostedSeasonEnd) =
  ending.lookAgain
  ending.showWork("Updating Managers")
  ending.forgetNames
  ending.endForManagers

proc endClubs(ending: HostedSeasonEnd) =
  ending.lookAgain
  ending.showWork("Updating Teams")
  ending.endForClubs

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
    ending.developPlayers)
  computer.standInForPart(shareOutAt, managersAt, proc (computer: Computer) = ending.shareOutAll)
  computer.standInForPart(managersAt, clubsAt, proc (computer: Computer) = ending.endManagers)
  computer.standInForPart(clubsAt, plansAt, proc (computer: Computer) = ending.endClubs)
  computer.standInForPart(plansAt, overAt, planSquads)
  computer.standInFor(replaceManagerAt, proc (computer: Computer; registers: Registers) =
    ending.lookAgain
    ending.forgetNames
    ending.letSomebodyCome(ManagerId(registers.readShort(eax)))
    ending.storeRandom)
