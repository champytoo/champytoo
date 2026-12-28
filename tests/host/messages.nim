## What the original keeps for its pages with a message or with a question.

import std/[options, strutils]
import io/texts
import original_saves/[addresses, game_reader, original_memory]
import sim/games
import ui/[display, letters, page, senders]

const
  oldPound = "œ"
    ## The sign of DOS, read as Windows does. Amounts have it that the original writes itself.
  colorsAt = [0xA3AF98'u32.listed, 0xA3AF96'u32.listed] ## of the next title: text and band

proc takeTitleColors(memory: OriginalMemory): Colors =
  ## The colors that the next title was to have. They are good for one title only.
  result = Colors(text: int(memory.read(colorsAt[0], int16)),
                  background: int(memory.read(colorsAt[1], int16)))
  memory.write(colorsAt[0], uint16(titleColors.text))
  memory.write(colorsAt[1], uint16(titleColors.background))

func date(memory: OriginalMemory; letter: Letter): Letter =
  ## The same with today's date.
  var game: Game
  memory.readFacts(game)
  result = letter
  (result.weekday, result.today) = (game.weekday, game.today)

func address*(memory: OriginalMemory; message: Message; answers: Answers): Letter =
  ## A message of the port with the name and the colors of the team or competition behind it.
  let sender = if not message.hasSender: none(Sender)
               elif message.competition.isSome:
                 some(memory.readCompetition(message.competition.get).senderOf)
               else: some(memory.readClub(message.team).senderOf)
  memory.date(message.address(answers, sender))

proc readLetter*(memory: OriginalMemory; heading, title, text: Address; isLine: bool;
                 answers: Answers): Letter =
  ## A message of the original.
  func read(place: Address): string = memory.readText(place).decode.replace(oldPound, "£")
  memory.date(Letter(heading: heading.read, colors: memory.takeTitleColors, title: title.read,
                     text: text.read, isLine: isLine, answers: answers))
