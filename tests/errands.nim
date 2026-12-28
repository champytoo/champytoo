## What somebody wants who opens the main menu, and which clicks bring them nearer to it. All else
## on the way is left to chance.

import std/sequtils
import sim/transfers/[other_players, own_players]
import ui/[approach, bars, contract, letters, main_menu, offer, player, squad, team_choice,
    team_fixtures]

type
  Errand* = enum
    ## What it is about.
    wander ## nothing, but to look around
    explore ## to click what has been clicked least so far
    seeOwn ## a player of their own: to sell or lend him, or to give him a contract
    getOther ## a player of somebody else
    outbid ## the same, for one whom another person wants already
    renewContract
    lendOwn
    borrowOther
    exchangePlayers ## for one of somebody else
    arrangeFriendly
    findPlayer ## the search
    changeTeams ## tactics
    changeJobs ## giving up a team, or asking for another one
    takeHoliday
    joinGame
  PageKind* = enum
    menuPage, managersPage, teamsPage, squadPage, playerPage, offerPage, contractPage, questionPage,
    fixturesPage, exchangePage, approachPage, optionsPage, otherPage
  Situation* = object
    ## What somebody sees who has to click.
    choices*: seq[int] ## the numbers of all that can be clicked
    lastClick*: int
    isForFriendly*: bool ## a team that is chosen now is to play a friendly match

const
  question = @[noTarget, yesTarget]
  aboutOwn = {seeOwn, renewContract, lendOwn}
  dealing = aboutOwn + {getOther, outbid, borrowOther, exchangePlayers}
  hosting = @[ord(homeButton), ord(awayButton)]
  frontMenu* = MainItem.mapIt(ord(it))
  managersMenu = ManagersItem.mapIt(ord(it))

func contains(choices: seq[int]; numbers: seq[int]): bool = numbers.allIt(it in choices)

func isFixturesPage(choices: seq[int]): bool =
  const always = @[ord(TeamTarget.printButton), ord(playedDaysButton), ord(wholeSeasonButton),
                   ord(previousScreen), ord(nextScreen)]
  choices != frontMenu and choices.contains(always) and 8 notin choices and
    firstKindTarget notin choices

func recognize*(choices: seq[int]): PageKind =
  ## Which page has these buttons?
  let others = choices.filterIt(it != doneTarget)
  if choices == frontMenu: menuPage
  elif choices == question: questionPage
  elif others == managersMenu: managersPage
  elif choices.isFixturesPage: fixturesPage
  elif shirtTarget in choices or nameTarget in choices and 0 notin choices: squadPage
  elif firstKindTarget in choices: teamsPage
  elif choices.contains(@[acceptTarget, refuseTarget]) and makeOfferTarget notin choices:
    approachPage
  elif offerTarget in choices and firstPartTarget in choices: contractPage
  elif makeOfferTarget in choices and ord(contractTopic) notin choices: offerPage
  elif choices.contains(PlayerTopic.mapIt(ord(it))) and 10 notin choices: playerPage
  elif others.len > 0 and others.allIt(it <= ord(sendToReserves)): optionsPage
  elif others.contains(@[exchangeTarget, firstExchangeTarget]): exchangePage
  else: otherPage

func inRange(choices: seq[int]; first, last: int): seq[int] =
  choices.filterIt(it in first .. last)

func leadOnMenu(errand: Errand): seq[int] =
  case errand
  of wander, explore: @[]
  of aboutOwn, getOther, outbid, borrowOther, exchangePlayers, arrangeFriendly, changeTeams:
    @[ord(squadsItem)]
  of findPlayer: @[ord(transfersItem)]
  of changeJobs, takeHoliday, joinGame: @[ord(managersItem)]

func leadOnManagers(errand: Errand): seq[int] =
  case errand
  of changeJobs: @[ord(jobNewsItem), ord(resignItem)]
  of takeHoliday: @[ord(holidayItem)]
  of joinGame: @[ord(addItem)]
  of wander, explore, findPlayer, changeTeams, dealing, arrangeFriendly: @[]

func leadOnTeams(errand: Errand; situation: Situation): seq[int] =
  template choices: untyped = situation.choices
  const withTeams = aboutOwn + {changeTeams, arrangeFriendly, takeHoliday}
  if situation.isForFriendly or errand notin withTeams: @[]
  elif choices.len == inRange(choices, firstPageTarget, doneTarget).len: @[firstKindTarget]
  else: choices.inRange(0, 2) # those of people come first

func leadOnSquad(errand: Errand; choices: seq[int]): seq[int] =
  if errand in dealing: choices.inRange(nameTarget, shirtTarget - 1)
  elif errand == changeTeams: @[ord(tacticsButton)]
  elif errand == arrangeFriendly: @[ord(fixturesButton)]
  else: @[]

func leadOnOptions(errand: Errand): seq[int] =
  ## What to do about a player. The same numbers mean something else for one of another club.
  case errand
  of renewContract: @[ord(offerContract)]
  of lendOwn: @[ord(listForLoan)]
  of borrowOther: @[ord(approachForLoan)]
  of exchangePlayers, outbid: @[ord(approachToBuy)]
  of wander, explore, seeOwn, getOther, arrangeFriendly, findPlayer, changeTeams, changeJobs,
      takeHoliday, joinGame: @[]

func leadOnFixtures(errand: Errand; choices: seq[int]): seq[int] =
  if errand != arrangeFriendly: return
  let offered = choices.inRange(ord(offeredMatch), ord(offeredMatch) + daysPerPage - 1)
  if offered.len > 0: offered
  elif ord(homeButton) in choices: hosting & ord(nextScreen)
  else: @[ord(wholeSeasonButton)]

func leadOnExchange(situation: Situation): seq[int] =
  ## Before somebody can be chosen the button for it has to be on. Otherwise his page opens.
  if situation.lastClick == exchangeTarget:
    situation.choices.filterIt(it notin [doneTarget, exchangeTarget])
  else: @[exchangeTarget]

func leadOn*(errand: Errand; situation: Situation): seq[int] =
  ## The buttons that are good for an errand, or none if all are.
  template choices: untyped = situation.choices
  if errand == explore: return @[]
  let good = case choices.recognize
    of menuPage: errand.leadOnMenu
    of managersPage: errand.leadOnManagers
    of teamsPage: errand.leadOnTeams(situation)
    of squadPage: errand.leadOnSquad(choices)
    of playerPage:
      if errand in dealing + {findPlayer}: choices.inRange(ord(manage), ord(callUp)) else: @[]
    of offerPage:
      if errand == exchangePlayers: @[exchangeTarget, makeOfferTarget] else: @[makeOfferTarget]
    of exchangePage: situation.leadOnExchange
    of approachPage: @[acceptTarget, acceptTarget, exchangeTarget]
    of contractPage: @[offerTarget]
    of questionPage: @[yesTarget]
    of fixturesPage: errand.leadOnFixtures(choices)
    of optionsPage: errand.leadOnOptions
    of otherPage: @[]
  good.filterIt(it in choices)
