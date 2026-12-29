## Telling the player why no game can be made from a database.

import std/[sequtils, strutils]
import ../io/databases
import ../sim/start/database_faults
import display, languages

const mostFaults = 6 ## that the page has room for

func describe*(error: DatabaseError): string =
  ## Why a file cannot be read.
  case error.problem
  of noDatabase: tr("it is damaged, or no database", context = "The file ... cannot be read: ...")
  of differentParts:
    tr("its two parts do not have the same fields", context = "The file ... cannot be read: ...")
  of lacksField:
    tr("it has no field <{field}>", context = "The file ... cannot be read: ...",
       field = error.field)

func describe(fault: DatabaseFault): string =
  case fault.kind
  of unreadableFile:
    tr("The file {file} cannot be read: {reason}.", file = fault.name.toUpperAscii,
       reason = fault.reason)
  of lacksCountry: tr("There is no country called <{country}>.", country = fault.name)
  of wrongClubCount:
    tr("The division <{division}> has {number} clubs, and needs {needed}.", division = fault.name,
       number = fault.clubs, needed = fault.neededClubs)

func tellFaults*(faults: seq[DatabaseFault]; heading, folder: string): Message =
  ## What is wrong, as far as there is room for it.
  let shown = faults[0 ..< min(faults.len, mostFaults)]
  let rest = faults.len - shown.len
  let start = tr("A game with these leagues cannot be made from this database. Its files are in " &
                 "<{folder}>.", folder = folder)
  var texts = start & shown.map(describe)
  if rest > 0:
    texts.add trCount(rest, "There is {count} more mistake.", "There are {count} more mistakes.")
  Message(heading: heading, title: tr"Mistakes in the Database", text: texts.join(" >"))
