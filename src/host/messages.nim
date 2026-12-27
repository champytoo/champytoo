## What the original keeps for its pages with a message or with a question.

import std/[options, strutils]
import ../io/texts
import ../sim/games
import ../ui/[display, letters, page]
import guest_memory, layout, live_game

const
  oldPound = "\u009C" ## as DOS wrote it; amounts have it that the original writes itself
  colorsAt = [0xA3AF98'u32.listed, 0xA3AF96'u32.listed] ## of the next title: text and band

proc takeTitleColors(memory: GuestMemory): Colors =
  ## The colors that the next title was to have. They are good for one title only.
  result = Colors(text: int(memory.read(colorsAt[0], int16)),
                  background: int(memory.read(colorsAt[1], int16)))
  memory.write(colorsAt[0], uint16(titleColors.text))
  memory.write(colorsAt[1], uint16(titleColors.background))

func date(memory: GuestMemory; letter: Letter): Letter =
  ## The same with today's date.
  var game: Game
  memory.readFacts(game)
  result = letter
  (result.weekday, result.today) = (game.weekday, game.today)

func orUsual(colors: Colors): Colors =
  ## A competition can lack its colors. They are 0 then.
  Colors(text: if colors.text == 0: softYellow else: colors.text,
         background: if colors.background == 0: red else: colors.background)

func address*(memory: GuestMemory; message: Message; answers: Answers): Letter =
  ## A message of the port with the name and the colors of the team or competition behind it.
  result = Letter(heading: message.heading, colors: message.colors.get(titleColors),
                  title: message.title, text: message.text, isLine: message.isLine,
                  answers: answers)
  if message.heading == "":
    if message.competition.isSome:
      let competition = memory.readCompetition(message.competition.get)
      (result.heading, result.colors) = (competition.name, competition.colors.orUsual)
    else:
      let club = memory.readClub(message.team)
      (result.heading, result.colors) = (club.englishLongName, club.homeColors)
    if message.title == "": result.isLine = true
  result = memory.date(result)

proc readLetter*(memory: GuestMemory; heading, title, text: Address; isLine: bool;
                 answers: Answers): Letter =
  ## A message of the original.
  func read(place: Address): string = memory.readText(place).decode.replace(oldPound, "£")
  memory.date(Letter(heading: heading.read, colors: memory.takeTitleColors, title: title.read,
                     text: text.read, isLine: isLine, answers: answers))
