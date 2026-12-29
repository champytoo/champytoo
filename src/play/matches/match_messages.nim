## Telling the player about matches.

import std/options
import ../../sim/games
import ../../ui/[bars, display, languages, match_news, page]
import match_planner

const
  drawButtonArea = area(0, 57, 101, 21)
  drawTarget = 2

func toMessage(news: MatchNews; competition: CompetitionId): Message =
  Message(competition: some(competition), title: news.title, text: news.text)

proc tell*(display: Display; competition: CompetitionId; news: Option[MatchNews]) =
  ## Show a message about a match, if there is one.
  if news.isSome: display.tell(news.get.toMessage(competition))

proc tellAboutDraw(display: Display; planner: MatchPlanner; competition: CompetitionId;
                   news: MatchNews) =
  ## Show a message from which one can look at the whole draw and come back.
  var buttons = newPage(display.lettering)
  buttons.addBar(drawButtonArea, [barButton(some(drawTarget), @[tr"View Draw"], tiny)])
  while true:
    if display.askAbout(news.toMessage(competition), buttons) == doneTarget: return
    display.visit: planner.showDraw(competition)

proc tell*(display: Display; planner: MatchPlanner; competition: CompetitionId;
           news: Option[MatchNews]) =
  ## Show a message about a match that may have been drawn, if there is one.
  if news.isNone: return
  if news.get.canSeeDraw: display.tellAboutDraw(planner, competition, news.get)
  else: display.tell(competition, news)
