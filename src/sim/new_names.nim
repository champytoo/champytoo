## Names for players who come up without being in the database: which ones a country has to offer.

import std/options
import lists, random

type
  NameKind* = enum
    otherName, firstName, familyName
  KnownName* = object
    ## One of the names in the table of all names of the game.
    kind*: NameKind
    nation*: Option[ClubId] ## where people are called so
    people*: int ## how many are called so
  Home* = object
    ## What part of the world a country is in.
    region*: int
    continent*: int ## by its number
  Kinship* = enum
    ## How much alike two countries are.
    same, sameRegion, sameContinent, foreign

const
  enoughNames = 50
  repeatOdds = 8 ## one family name in so many can be there twice

func findKinship*(homes: openArray[Home]; one, other: ClubId): Kinship =
  template home(id: ClubId): Home = homes[int(id)]
  if one == other: same
  elif one.home.region == other.home.region: sameRegion
  elif one.home.continent == other.home.continent: sameContinent
  else: foreign

func beginNames*(start: int; kind: NameKind; whim: int): Random =
  ## The generator that decides where a list of names begins, which is the same each time.
  const whimWorth = 256
  Random(state: uint32(start + ord(kind) + whim * whimWorth))

func listNames*(names: openArray[KnownName]; homes: openArray[Home]; nation: ClubId;
                kind: NameKind; random: var Random): seq[int] =
  ## The names of a kind that a new player from this country could have, by their places in the
  ## table. Its own names are there twice; those of other countries only if it has too few.
  let start = random.below(names.len)
  var isTaken = newSeq[bool](names.len)
  for wanted in [same, same, sameRegion, sameContinent, foreign]:
    for i in 0 ..< names.len:
      if wanted != same and result.len >= enoughNames: break
      let place = (start + i) mod names.len
      let name = names[place]
      if name.kind != kind or name.nation.isNone or isTaken[place]: continue
      if homes.findKinship(nation, name.nation.get) != wanted: continue
      result.add place
      if random.below(repeatOdds) > 0 and kind == familyName: isTaken[place] = true
