## Names of towns, clubs and people that are made up, put together from syllables.

import std/[sets, strutils]
import sim/random

type NameMaker* = object
  ## Makes names, but none twice.
  random*: Random
  used: HashSet[string]

const
  townPrefixes = ["", "", "Upper ", "Little ", "East ", "Old "]
  townStarts = ["Quarn", "Zell", "Wexing", "Umber", "Yarrow", "Thrim", "Oxley", "Plumb", "Kestr",
                "Jarv", "Hobble", "Glim", "Fennow", "Drizz", "Crumb", "Bramble", "Osk", "Velm",
                "Tusk", "Skell", "Murk", "Nettle", "Quill", "Zand"]
  townEnds = ["wick", "stow", "mere", "ditch", "holm", "gate", "bury", "fold", "thorpe", "ness",
              "combe", "haven", "marsh", "cairn", "beck", "moor", "ridge", "pool", "wold", "shaw"]
  clubEnds = ["", " Lanterns", " Kettles", " Otters", " Badgers", " Anchors", " Millers' Own",
              " Weavers", " Owls' Nest", " Foxgloves"]
  groundEnds = [" Road", " Park", " Lane", " Meadow", " Yard", " Field"]
  nameStarts = ["Bra", "Dro", "Fi", "Gwo", "Ha", "Jo", "Ke", "Lu", "Mi", "No", "Pra", "Ri", "Sko",
                "Ta", "U", "Ve", "Wi", "Ya", "Zo", "Ele"]
  nameMiddles = ["", "bra", "di", "gro", "ka", "lli", "mo", "nna", "ppo", "ra", "sti", "vu"]
  nameEnds = ["bbo", "dax", "fen", "gorn", "kul", "lme", "mund", "nix", "per", "quist", "rrow",
              "sk", "tch", "vik", "zum"]

func pick*[T](random: var Random; values: openArray[T]): T = values[random.below(values.len)]

func between*(random: var Random; low, high: int): int = low + random.below(high - low + 1)
  ## A number from `low` to `high`.

func make(maker: var NameMaker; parts: varargs[seq[string]]): string =
  ## A new name with one piece of each part. There have to be far more than are needed.
  while true:
    result = ""
    for part in parts: result.add maker.random.pick(part)
    if not maker.used.containsOrIncl(result): return

func makeTown*(maker: var NameMaker): string = maker.make(@townPrefixes, @townStarts, @townEnds)

func makeClub*(maker: var NameMaker; town: string): string =
  ## A club of a town, whose name is new.
  town & maker.random.pick(clubEnds)

func makeGround*(maker: var NameMaker): string =
  maker.random.pick(townStarts) & maker.random.pick(townEnds) & maker.random.pick(groundEnds)

func makePerson*(maker: var NameMaker): tuple[first, family: string] =
  ## Two people can share a first name, but hardly a whole one.
  template draw(values: untyped): string = maker.random.pick(values)
  (capitalizeAscii(draw(nameStarts) & draw(nameEnds)),
   capitalizeAscii(draw(nameStarts) & draw(nameMiddles) & draw(nameEnds)))
