## Random numbers that the original draws for nothing.

import host/computer

proc wasteNoLuck*(computer: Computer) =
  ## The original draws a number that it does not use whenever a team is to be chosen.
  const (chooseTeamAt, randomNumber) = (0x753A0'u32, 0x1E3C8'u32)
  let isChoosing = new bool
  computer.onReaching(chooseTeamAt, proc (computer: Computer) = isChoosing[] = true)
  computer.onReaching(randomNumber, proc (computer: Computer) =
    if isChoosing[]: computer.returnFromRoutine
    isChoosing[] = false)
