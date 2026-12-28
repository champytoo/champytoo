## Names for players who come up without being in the database: which ones a country has to offer.

import std/options
import ../[clubs, lists, random]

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

func beginNames*(start: int; kind: NameKind; personality: int): Random =
  ## The generator that decides where a list of names begins, which is the same each time.
  Random(state: uint32(start + ord(kind) + personality * personalities))

func sortByKinship(names: openArray[KnownName]; homes: openArray[Home]; nation: ClubId;
                   kind: NameKind; start: int): array[Kinship, seq[int]] =
  ## The places of the names of a kind, beginning somewhere in the table. There are many thousands
  ## of names from abroad, so these are only as many as anybody can need.
  result = default(array[Kinship, seq[int]])
  for i in 0 ..< names.len:
    let place = if start + i < names.len: start + i else: start + i - names.len
    let name = names[place]
    if name.kind != kind or name.nation.isNone: continue
    let kinship = homes.findKinship(nation, name.nation.get)
    if kinship == same or result[kinship].len < enoughNames: result[kinship].add place

func listNames*(names: openArray[KnownName]; homes: openArray[Home]; nation: ClubId;
                kind: NameKind; random: var Random): seq[int] =
  ## The names of a kind that a new player from this country could have, by their places in the
  ## table. Its own names are there twice; those of other countries only if it has too few.
  let places = names.sortByKinship(homes, nation, kind, start = random.below(names.len))
  var isTaken = newSeq[bool](names.len)
  result = @[]
  for wanted in [same, same, sameRegion, sameContinent, foreign]:
    for place in places[wanted]:
      if wanted != same and result.len >= enoughNames: break
      if isTaken[place]: continue
      result.add place
      if random.below(repeatOdds) > 0 and kind == familyName: isTaken[place] = true
