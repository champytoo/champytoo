## The names of everybody and everything in a game. Each is written down once, however many
## share it, and in one spelling: capitals do not make another name.

import std/[algorithm, options, strutils, tables]
import lists

type
  NameHolder* = enum
    ## What has a name.
    competitions, clubs, nations, firstNames, familyNames, places
      ## Places are towns and grounds, along with all other texts.
  SharedName* = object
    text*: string
    holder*: NameHolder
    owner*: int
      ## The number of what has the name, or for people that of the country where they are from.
    uses*: int
  NameBook* = object
    ## All names, in the order in which they came.
    names*: seq[SharedName]
    numbers: Table[string, int] ## of each name, by a text that no other name has
  NameIndex* = object
    ## Whom the names of one kind belong to, for finding somebody who is only known by a name.
    entries: seq[tuple[name: string, owner: int]] ## in capitals, and in the order of the alphabet

const
  people = {firstNames, familyNames}
  nowhere = -1 ## the owner of a name that somebody without a country was the first to have

func toCapitals*(text: string): string =
  ## A text in capitals, also those of its letters that have an accent.
  const accented = '\xA0' .. '\xBD' ## the second byte of each, after C3
  result = text.toUpperAscii
  for i in 1 ..< result.len:
    if result[i - 1] == '\xC3' and result[i] in accented: result[i] = char(ord(result[i]) - 0x20)

func keyOf(name: SharedName): string =
  ## Two people have to come from the same country to share a name.
  $ord(name.holder) & " " & (if name.holder in people: $name.owner else: "") & " " &
    name.text.toCapitals

func note*(book: var NameBook; name: SharedName) =
  ## Write a name into the book that is not there yet.
  book.numbers[name.keyOf] = book.names.len
  book.names.add name

func numberOf*(book: NameBook; text: string; holder: NameHolder; owner = 0): Option[int] =
  ## Where a name is in the book.
  let key = SharedName(text: text, holder: holder, owner: owner).keyOf
  if key in book.numbers: some(book.numbers[key]) else: none(int)

func share*(book: var NameBook; text: string; holder: NameHolder; owner: int): string =
  ## Give somebody a name, and return it as it is spelled in the book. A `*` at its end does not
  ## belong to it.
  var name = SharedName(text: text, holder: holder, owner: owner, uses: 1)
  name.text.removeSuffix '*'
  let known = book.numbers.getOrDefault(name.keyOf, -1)
  if known < 0:
    book.note name
    return name.text
  inc book.names[known].uses
  book.names[known].text

func findAny*(book: NameBook; text: string; holder: NameHolder): Option[int] =
  ## Where a name is in the book for the first time, whichever country its owner is from.
  let wanted = text.toCapitals
  for number, name in book.names:
    if name.holder == holder and name.text.len == wanted.len and name.text.toCapitals == wanted:
      return some(number)

func shareAny*(book: var NameBook; text: string; holder: NameHolder): string =
  ## Give a name to a person who is from no country. It can be one that somebody from any country
  ## has.
  let known = book.findAny(text, holder)
  if known.isNone: return book.share(text, holder, nowhere)
  inc book.names[known.get].uses
  book.names[known.get].text

func index*(book: NameBook; holder: NameHolder): NameIndex =
  for name in book.names:
    if name.holder == holder: result.entries.add (name.text.toCapitals, name.owner)
  result.entries.sort

func find*(index: NameIndex; text: string): Option[int] =
  ## Whose name this is, or else whose name begins like it, the first in the alphabet.
  let wanted = text.toCapitals
  if wanted == "": return none(int)
  let place = index.entries.lowerBound((wanted, low(int)))
  if place < index.entries.len and index.entries[place].name.startsWith(wanted):
    some(index.entries[place].owner)
  else: none(int)

func findTeam*(index: NameIndex; name: string): Option[ClubId] =
  ## The club or country with a name.
  let found = index.find(name)
  if found.isSome: some(ClubId(found.get)) else: none(ClubId)

func findNation*(index: NameIndex; name: string): ClubId =
  ## The country that somebody is from. Everybody has one.
  let found = index.findTeam(name)
  if found.isNone: raise newException(ValueError, "there is no country called " & name)
  found.get
