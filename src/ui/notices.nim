## Short messages that belong to no single page, and who they are from.

import std/options
import ../sim/[calendar, games]
import ../sim/competitions/fixtures
import display, languages, lettering, letters, page, wording

# --- Notices ---
# Messages that more than one page has.

const gameName* = "Championship Manager 97-98"

func needsManager*(): Message =
  Message(heading: tr"Option Unavailable",
          text: tr"This option is only available when there are participating managers.")

func noPrinter*(): Message =
  ## What `Print` says, as nobody has a printer like that any more.
  Message(heading: tr"Option Unavailable",
          text: tr"ChampyToo cannot print. F12 on the keyboard saves a picture of the page.")

func tellSaving*(name: string): Message =
  ## The game is being saved, which has this name.
  Message(heading: tr"Accessing Hard Disk", isLine: true,
          text: tr("Saving <{name}> data", name = name))

const reportsPage = "https://github.com/champytoo/champytoo/issues"

func tellReport*(file, folder: string; wasStuck, needsComputer: bool): Message =
  ## Something went wrong the last time, and there is a file about it. Some devices hide its folder,
  ## so that the player `needsComputer` to get there.
  let start =
    if wasStuck: tr("ChampyToo was still busy when you closed it the last time. If it was stuck, " &
                    "please report that.")
    else: tr("ChampyToo stopped because of an error. Please report it, so that it can be repaired.")
  var advice = tr("Go to {page}, say what you did last, and send along the file {file}. It says " &
                  "where in the program that was. It also has your autosave, which often leads " &
                  "back to the error. Everybody can see what you send, also the names of your " &
                  "managers. >It is in this folder: >{folder}",
                  page = reportsPage, file = file, folder = folder)
  if needsComputer: advice.add " >" & tr"Connect this device to a computer to get there."
  Message(heading: gameName, title: tr"Something Went Wrong", text: start & " >" & advice)

# --- Senders ---
# Who a message is from: the team or the competition that it is about gives its page a heading and
# colors.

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
                  answers: answers, expectsYes: message.expectsYes)
  if sender.isSome:
    (result.heading, result.colors) = (sender.get.name, sender.get.colors)

# --- Day notes ---
# Small notes at the upper right edge of whatever page is shown, while the days go by.

const
  rightEdge = 635
  resultY = 57
  leastWidth = 200
  resultHeight = 18
  margin = 20

type Note* = object
  ## A note, and the place where it is.
  page*: Page
  area*: Area

func showDay*(lettering: Lettering; date: Date): Note =
  ## The day that begins.
  result = Note(page: newPage(lettering), area: dateArea)
  result.page.addDate(date.weekday, date)

func showProgress*(lettering: Lettering; date: Date; percent: int): Note =
  ## How much of the day is over.
  result = Note(page: newPage(lettering), area: dateArea)
  result.page.addNote(dateArea, date.shortDate & " / " & $percent & "%")

func showResult*(lettering: Lettering; names: array[MatchSide, string];
                 goals: array[MatchSide, int]): Note =
  ## How a match has ended.
  let text = names[homeSide] & " " & $goals[homeSide] & " " & names[awaySide] & " " &
    $goals[awaySide]
  let width = max(leastWidth, lettering.width(text, tiny) + margin)
  result = Note(page: newPage(lettering), area: area(rightEdge - width, resultY, width,
                                                     resultHeight))
  result.page.addNote(result.area, text)
