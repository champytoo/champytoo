## What players, managers and clubs of a world have in common at the end of a season: pages, and
## names for those who are new.

import std/sequtils
import ../../sim/players/[new_names, new_players]
import ../../ui/[display, season_news]
import ../../world/guests
import everybody
export display, everybody, season_news

type YearEnd* = ref object
  people*: People
  gone*: set[int16] ## the numbers of players whose place somebody else has by now
  names: seq[KnownName] ## that somebody new can get, once somebody needs one

template game*(ending: YearEnd): untyped = ending.people.market.game

template world*(ending: YearEnd): World = ending.people.world

template random*(ending: YearEnd): untyped = ending.people.random

proc showWork*(ending: YearEnd; work: string) =
  ## Show what takes a while now.
  let page = describeSeasonEnd(ending.game.season, work)
  ending.people.offMarket: ending.people.display.showBusy(page)

proc tell*(ending: YearEnd; page: Message) =
  ending.people.whileOthersAct: ending.people.display.tell(page)

proc drawName*(ending: YearEnd; nation: ClubId): tuple[first, second: string] =
  ## A name that somebody from a country could have.
  template known: untyped = ending.world.names.names
  if ending.names.len == 0: ending.names = known.map(toKnownName)
  template personality: untyped = ending.game.clubs[nation].personality
  let homes = ending.game.listHomes
  let first = listSomeNames(ending.names, homes, nation, personality, firstName, ending.random)
  let choice = NameChoice(first: first, family: listSomeNames(
    ending.names, homes, nation, personality, familyName, ending.random))
  let drawn = choice.drawNames(ending.names, proc (place: int): string = known[place].text,
                               ending.random)
  (known[drawn.first].text, known[drawn.family].text)
