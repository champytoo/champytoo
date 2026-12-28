## Telling the player why no game can be made from a database.

import std/[sequtils, strutils]
import ../sim/database_faults
import display

const mostFaults = 6 ## that the page has room for

func describe(fault: DatabaseFault): string =
  case fault.kind
  of unreadableFile:
    "The file " & fault.name.toUpperAscii & " cannot be read: " & fault.reason & "."
  of lacksCountry: "There is no country called <" & fault.name & ">."
  of lacksUnknownClub:
    "There is no club called <Minor Team>. It stands for all clubs that are not in the database."
  of wrongClubCount:
    "The division <" & fault.name & "> has " & $fault.clubs & " clubs, and needs " &
      $fault.neededClubs & "."

func tellFaults*(faults: seq[DatabaseFault]; heading, folder: string): Message =
  ## What is wrong, as far as there is room for it.
  let shown = faults[0 ..< min(faults.len, mostFaults)]
  let rest = faults.len - shown.len
  let texts = shown.map(describe) & (if rest > 0: @["There are " & $rest & " more mistakes."]
                                     else: @[])
  Message(heading: heading, title: "Mistakes in the Database",
          text: "A game with these leagues cannot be made from this database. Its files are in <" &
            folder & ">. >" & texts.join(" >"))
