## Lists every text that the game says, for translators.
##
##     tools/bin/nim c -r tools/texts.nim > work/champytoo.pot
##
## A program for translators, such as Poedit, makes a file for a language from that, or brings an
## older one up to date. The compiler has collected the texts, so none that is marked is missing.

import std/[algorithm, strutils, tables]
import ui/languages
{.push warning[UnusedImport]: off.}
import play/whole_game
{.pop.}

const all = static(listTexts())

func quoted(text: string): string =
  "\"" & text.multiReplace(("\\", "\\\\"), ("\"", "\\\""), ("\n", "\\n")) & "\""

func byPlace(one, other: ListedText): int = cmp(one.place, other.place)

proc write() =
  echo "msgid \"\"\nmsgstr \"\"\n\"Content-Type: text/plain; charset=UTF-8\\n\"\n"
  var places: OrderedTable[(string, string), seq[ListedText]]
  for text in all.sorted(byPlace): places.mgetOrPut((text.context, text.text), @[]).add text
  for same in places.values:
    var shown: seq[string]
    for text in same:
      if text.place notin shown:
        shown.add text.place
        echo "#: ", text.place
    let text = same[0]
    if text.context != "": echo "msgctxt ", text.context.quoted
    echo "msgid ", text.text.quoted
    if text.plural == "": echo "msgstr \"\"\n"
    else:
      echo "msgid_plural ", text.plural.quoted
      echo "msgstr[0] \"\"\nmsgstr[1] \"\"\n"

write()
