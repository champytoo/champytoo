## Where a day of the players stands while a page about one of them is shown.
##
## A snapshot from the middle of the port's own work begins that work again. A day must not be lived
## twice, so all that has happened is in the original's memory before a page is shown, and here is
## noted what comes after it.

import std/options
import io/texts
import mode/player_days
import original_saves/original_memory
import day_stamps, layout

type
  DayPause* = object
    place*: DayPlace ## what the page is about
    aftermath*: Aftermath ## what to do when it was read
    isQuestion*: bool
    page*: Message

const
  pausedDayAt = pausePlace
  playerAt = pausePlace + 4
  teamAt = pausePlace + 6
  stepAt = pausePlace + 8
  aftermathAt = pausePlace + 9
  isQuestionAt = pausePlace + 10
  titleAt = pausePlace + 0x10
  textAt = pausePlace + 0x110

proc notePage*(memory: OriginalMemory; page: Message) =
  ## Remember what is shown. It is of use only together with a note about when.
  memory.write(teamAt, int16(page.team))
  memory.writeBytes(titleAt, page.title.encode & "\0")
  memory.writeBytes(textAt, page.text.encode & "\0")

proc readPage*(memory: OriginalMemory): Message =
  ## The page that was shown.
  Message(team: ClubId(memory.read(teamAt, int16)), title: memory.readText(titleAt).decode,
          text: memory.readText(textAt).decode)

proc note*(memory: OriginalMemory; pause: DayPause) =
  ## Let the day go on like this if the computer begins again.
  memory.write(playerAt, int16(pause.place.player))
  memory.write(stepAt, uint8(ord(pause.place.step)))
  memory.write(aftermathAt, uint8(ord(pause.aftermath)))
  memory.write(isQuestionAt, uint8(pause.isQuestion))
  memory.notePage(pause.page)
  memory.stampToday(pausedDayAt)

proc forgetPause*(memory: OriginalMemory) = memory.clearStamp(pausedDayAt)
  ## The day goes on, or is over.

proc readPause*(memory: OriginalMemory): Option[DayPause] =
  ## None if a day begins.
  if not memory.isFromToday(pausedDayAt): return none(DayPause)
  some(DayPause(
    place: DayPlace(player: PlayerId(memory.read(playerAt, int16)),
                    step: DayStep(memory.read(stepAt, uint8))),
    aftermath: Aftermath(memory.read(aftermathAt, uint8)),
    isQuestion: memory.read(isQuestionAt, uint8) != 0,
    page: memory.readPage))
