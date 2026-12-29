## Lists every text that the game says, for translators.
##
##     tools/bin/nim c -r tools/texts.nim > work/champytoo.pot
##     tools/bin/nim c -r tools/texts.nim longer > work/longer.po
##
## A program for translators, such as Poedit, makes a file for a language from that, or brings an
## older one up to date. The compiler has collected the texts, so none that is marked is missing.
##
## `longer` makes up a language instead, which has accents on its vowels and longer words, as many
## languages have. `champytoo --translation=work/longer.po` then shows which pages have too little
## room, and what nobody can translate yet: that has no accents.

import std/[algorithm, os, strutils, tables]
import ui/languages
{.push warning[UnusedImport]: off.}
import play/whole_game
{.pop.}

const all = static(listTexts())

func quoted(text: string): string =
  "\"" & text.multiReplace(("\\", "\\\\"), ("\"", "\\\""), ("\n", "\\n")) & "\""

func byPlace(one, other: ListedText): int = cmp(one.place, other.place)

func lengthen(text: string): string =
  ## The same text in the made-up language: about a third longer. Names in braces stay.
  result = ""
  var isName = false
  for letter in text:
    if letter == '{': isName = true
    elif letter == '}': isName = false
    let accented = if isName: "" else:
      case letter
      of 'a': "áa"
      of 'e': "ée"
      of 'i': "íi"
      of 'o': "óo"
      of 'u': "úu"
      of 'A': "Á"
      of 'E': "É"
      of 'I': "Í"
      of 'O': "Ó"
      of 'U': "Ú"
      else: ""
    if accented == "": result.add letter
    else: result.add accented

proc write(isLonger: bool) =
  ## Without a translation, or in the made-up language.
  func other(text: string): string = (if isLonger: text.lengthen else: "").quoted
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
    if text.plural == "": echo "msgstr ", text.text.other, "\n"
    else:
      echo "msgid_plural ", text.plural.quoted
      echo "msgstr[0] ", text.text.other, "\nmsgstr[1] ", text.plural.other, "\n"

write(isLonger = "longer" in commandLineParams())
