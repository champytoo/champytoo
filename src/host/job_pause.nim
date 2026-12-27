## Where the jobs of a day stand while a page about one of them is shown.
##
## A snapshot from the middle of the port's own work begins that work again. No team may have the
## same day twice, so here is noted which one it is, and with what luck its day began.

import std/options
import ../sim/[lists, random]
import day_stamps, guest_memory, layout, live_game

type
  JobStep* = enum
    ## What is done for a team in a day.
    decision, opinion
  JobPause* = object
    team*: ClubId
    step*: JobStep
    random*: Random ## as it was before this step

const
  pausedDayAt = jobPausePlace
  randomAt = jobPausePlace + 4
  teamAt = jobPausePlace + 8
  stepAt = jobPausePlace + 10
  guestAt = jobPausePlace + 12 ## the number after that of a manager who looks at a team, or 0
  guestClubAt = jobPausePlace + 14 ## where he really is, or -1

proc note*(memory: GuestMemory; pause: JobPause) =
  ## Let the day go on like this if the computer begins again.
  memory.write(randomAt, pause.random.state)
  memory.write(teamAt, int16(pause.team))
  memory.write(stepAt, uint8(ord(pause.step)))
  memory.stampToday(pausedDayAt)

proc forgetJobPause*(memory: GuestMemory) =
  ## The day is over.
  for start in countup(jobPausePlace, guestClubAt, 4): memory.write(start, 0'u32)

func readJobPause*(memory: GuestMemory): Option[JobPause] =
  ## None if a day begins.
  if not memory.isFromToday(pausedDayAt): return none(JobPause)
  some(JobPause(team: ClubId(memory.read(teamAt, int16)),
                step: JobStep(memory.read(stepAt, uint8)),
                random: Random(state: memory.read(randomAt, uint32))))

proc letVisit*(memory: GuestMemory; id: ManagerId; team: ClubId) =
  ## Let a manager look at a team as if it were his, until `endVisit`.
  var manager = memory.readManager(id)
  memory.write(guestClubAt, if manager.club.isSome: int16(manager.club.get) else: -1'i16)
  memory.write(guestAt, uint16(int(id) + 1))
  manager.club = some(team)
  memory.writeManager(id, manager)

proc endVisit*(memory: GuestMemory) =
  ## Put the manager who looked at another team back, if there is one.
  let guest = int(memory.read(guestAt, uint16))
  if guest == 0: return
  let (id, club) = (ManagerId(guest - 1), memory.read(guestClubAt, int16))
  var manager = memory.readManager(id)
  manager.club = if club < 0: none(ClubId) else: some(ClubId(club))
  memory.writeManager(id, manager)
  memory.write(guestAt, 0'u16)
