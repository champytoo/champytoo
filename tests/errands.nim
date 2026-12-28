## What somebody wants who opens the main menu, and which clicks bring them nearer to it. All else
## on the way is left to chance.

import std/[sequtils]

import ui/[bars, contract, letters, main_menu, offer, player, squad, team_choice]

type
  Errand* = enum
    ## What it is about.
    wander ## nothing, but to look around
    seeOwn ## a player of their own: to sell or lend him, or to give him a contract
    getOther ## a player of somebody else
    findPlayer ## the search
    changeTeams ## tactics
    changeJobs ## giving up a team, or asking for another one
    takeHoliday
  PageKind = enum
    menuPage, managersPage, teamsPage, squadPage, playerPage, offerPage, contractPage, questionPage,
    otherPage

const
  question = @[noTarget, yesTarget]
  dealing = {seeOwn, getOther}
  frontMenu* = MainItem.mapIt(ord(it))
  managersMenu = ManagersItem.mapIt(ord(it))

func contains(choices: seq[int]; numbers: seq[int]): bool = numbers.allIt(it in choices)

func recognize(choices: seq[int]): PageKind =
  ## Which page has these buttons?
  if choices == frontMenu: menuPage
  elif choices == question: questionPage
  elif choices.filterIt(it != doneTarget) == managersMenu: managersPage
  elif shirtTarget in choices or nameTarget in choices and 0 notin choices: squadPage
  elif firstKindTarget in choices: teamsPage
  elif offerTarget in choices and firstPartTarget in choices: contractPage
  elif makeOfferTarget in choices and ord(contractTopic) notin choices: offerPage
  elif choices.contains(PlayerTopic.mapIt(ord(it))) and 10 notin choices: playerPage
  else: otherPage

func inRange(choices: seq[int]; first, last: int): seq[int] =
  choices.filterIt(it in first .. last)

func leadOnMenu(errand: Errand; choices: seq[int]): seq[int] =
  case errand
  of wander: @[]
  of seeOwn, getOther, changeTeams: @[ord(squadsItem)]
  of findPlayer: @[ord(transfersItem)]
  of changeJobs, takeHoliday: @[ord(managersItem)]

func leadOnManagers(errand: Errand): seq[int] =
  case errand
  of changeJobs: @[ord(jobNewsItem), ord(resignItem)]
  of takeHoliday: @[ord(holidayItem)]
  of wander, seeOwn, getOther, findPlayer, changeTeams: @[]

func leadOn*(errand: Errand; choices: seq[int]): seq[int] =
  ## The buttons that are good for an errand on a page with these, or none if all are.
  case choices.recognize
  of menuPage: errand.leadOnMenu(choices)
  of managersPage: errand.leadOnManagers
  of teamsPage:
    if errand notin {seeOwn, changeTeams}: @[]
    elif choices.len == inRange(choices, firstPageTarget, doneTarget).len: @[firstKindTarget]
    else: choices.inRange(0, 2) # those of people come first
  of squadPage:
    if errand in dealing: choices.inRange(nameTarget, shirtTarget - 1)
    elif errand == changeTeams: choices.filterIt(it == ord(tacticsButton))
    else: @[]
  of playerPage:
    if errand in dealing + {findPlayer}: choices.inRange(ord(manage), ord(callUp)) else: @[]
  of offerPage: @[makeOfferTarget]
  of contractPage: @[offerTarget]
  of questionPage: @[yesTarget]
  of otherPage: @[]
