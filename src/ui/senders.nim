## Who a message is from: the team or the competition that it is about gives its page a heading and
## colors.

import std/options
import ../sim/games
import display, letters, page

type Sender* = object
  name*: string
  colors*: Colors

func orUsual(colors: Colors): Colors =
  ## A competition can lack its colors. They are 0 then.
  Colors(text: if colors.text == 0: softYellow else: colors.text,
         background: if colors.background == 0: red else: colors.background)

func senderOf*(club: Club): Sender = Sender(name: club.englishLongName, colors: club.homeColors)

func senderOf*(competition: Competition): Sender =
  Sender(name: competition.name, colors: competition.colors.orUsual)

func hasSender*(message: Message): bool = message.heading == ""
  ## Is it from a team or a competition? Others bring a heading of their own.

func address*(message: Message; answers: Answers; sender = none(Sender)): Letter =
  ## All that the page of a message shows but the date.
  result = Letter(heading: message.heading, colors: message.colors.get(titleColors),
                  title: message.title, text: message.text, isLine: message.isLine,
                  answers: answers)
  if sender.isSome:
    (result.heading, result.colors) = (sender.get.name, sender.get.colors)
    if message.title == "": result.isLine = true
