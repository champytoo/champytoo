## Texts in another language.
##
## Needs nothing of the original.

import std/[options, sequtils, strutils]
import io/[comments_file, game_files, translations]
import play/matches/match_show
import ui/[languages, lettering, page, page_parts]
import suites

type Fruit = enum
  apple = "Apple", pear = "Pear"

const
  colors = [english"Red", english"Green"]
  russian = """
# Something that every file begins with.
msgid ""
msgstr ""
"Language: ru\n"
"Plural-Forms: nplurals=3; plural=(n%10==1 && n%100!=11 ? 0 : "
"n%10>=2 && n%10<=4 && (n%100<10 || n%100>=20) ? 1 : 2);\n"

#: src/ui/page.nim
msgid "Done"
msgstr "Готово"

msgid "{name} leaves {club}."
msgstr "Из {club} "
"уходит {name}."

msgid "{count} match"
msgid_plural "{count} matches"
msgstr[0] "{count} матч"
msgstr[1] "{count} матча"
msgstr[2] "{count} матчей"

msgctxt "a month"
msgid "May"
msgstr "Май"

#, fuzzy
msgid "Back"
msgstr "Спина"

msgid "Red"
msgstr "Красный"

msgid "Pear"
msgstr "Груша"

msgid "Yes"
msgstr ""
"""

func describe(matches: int): string = trCount(matches, "{count} match", "{count} matches")

suite "languages":
  teardown: speak(Translations())

  test "are English to begin with":
    check tr"Done" == "Done"
    check tr("{name} leaves {club}.", club = "Ajax", name = "Kluivert") == "Kluivert leaves Ajax."
    check describe(1) == "1 match"
    check describe(0) == "0 matches"
    check colors[1].tr == "Green"
    check pear.trName == "Pear"

  test "can have words in another order, and other forms of them":
    speak(russian.readTranslations)
    check tr"Done" == "Готово"
    let news = tr("{name} leaves {club}.", club = "Ajax", name = "Kluivert")
    check news == "Из Ajax уходит Kluivert."
    for (count, form) in [(1, "матч"), (3, "матча"), (5, "матчей"),
                          (11, "матчей"), (22, "матча"), (121, "матч")]:
      check describe(count) == $count & " " & form
    check colors[0].tr == "Красный"
    check pear.trName == "Груша"

  test "tell apart what is one word in English":
    speak(russian.readTranslations)
    check tr("May", context = "a month") == "Май"
    check tr"May" == "May"

  test "leave in English what nobody has translated, or was not sure about":
    speak(russian.readTranslations)
    check tr"Back" == "Back"
    check tr"Yes" == "Yes"
    check apple.trName == "Apple"

  test "do not mind a value that looks like a name in braces":
    check tr("{name} leaves {club}.", name = "{club}", club = "Ajax") == "{club} leaves Ajax."

  test "are refused at once if they have a wrong rule for the forms of words":
    for rule in ["n %", "(n != 1", "n ? 1", "words"]:
      expect ValueError: discard russian.replace("n%10==1 && n%100!=11", rule).readTranslations

  test "have the first form of words where their rule leads to none":
    speak(russian.replace("n%10==1 && n%100!=11 ? 0", "n==1 ? -1").readTranslations)
    check describe(1) == "1 матч"

  test "do not mind a comment within a text":
    speak(russian.replace("\"уходит", "# Somebody's note.\n\"уходит").readTranslations)
    check tr"Yes" == "Yes"
    check tr"Done" == "Готово"

  test "are asked only for what the game says, with the forms of words":
    const texts = static(listTexts())
    var plurals, contexts = 0
    for text in texts:
      if not text.place.endsWith("tlanguages.nim"): continue
      if text.plural != "": inc plurals
      if text.context != "": inc contexts
    check plurals == 1
    check contexts == 1

  test "leave out a name with nothing in it, which would be the header of a translation":
    type Damage = enum
      noDamage = ""
      scratch = "Scratch"
    check noDamage.trName == ""
    check scratch.trName == "Scratch"
    const texts = static(listTexts())
    for text in texts: check text.text != ""

suite "comments on a match in another language":
  teardown: speak(Translations())
  const
    goal = "Goal for {1} !!|{2} could do nothing about it"
    germanGoal = "{2} ist machtlos !!|Tor für {1}"
  func readEnglish(name: string): string =
    if name == commentaryFile: "\"0600AGoal for <T> !!|And <T> is beaten\"" else: ""

  test "are those of the program, with the names in any order":
    speak(("msgid \"" & goal & "\"\nmsgstr \"" & germanGoal & "\"\n").readTranslations)
    let lines = readEnglish.readLines
    check lines.len == ownCommentary.readComments.len
    check lines.countIt(it.text == germanGoal and it.goalParts == {PartNumber(0)}) == 1

  test "stay those of the player's files until somebody has translated some":
    let own = @[CommentLine(number: 600, pause: longPause, goalParts: {PartNumber(0)},
                            text: "Goal for {1} !!|And {2} is beaten")]
    check readEnglish.readLines == own
    speak(russian.readTranslations)
    check readEnglish.readLines == own

suite "pages in another language":
  teardown: speak(Translations())
  let lettering = readGameFonts().measure
  const longText = "Player Search For Everybody"

  func sizesOf(page: Page): seq[TextSize] =
    page.strokes.filterIt(it.kind == textStroke).mapIt(it.size).deduplicate

  func textsOf(page: Page): seq[string] =
    page.strokes.filterIt(it.kind == textStroke).mapIt(it.text).deduplicate

  proc drawButton(texts: varargs[string]): Page =
    result = newPage(lettering)
    result.addButton(area(0, 0, 200, 40), texts, some(1), style(large, white), box(gray))

  test "have smaller letters where a text does not fit":
    check drawButton(longText).textsOf == ["Player Search For Ever."]
    speak(russian.readTranslations)
    let page = drawButton(longText, "One")
    check page.textsOf == [longText, "One"]
    check page.sizesOf == [small]
    check drawButton("One").sizesOf == [large]

  test "have smaller letters where a paragraph needs too many rows":
    proc write(): Page =
      result = newPage(lettering)
      result.addParagraphs(area(0, 0, 200, 20), longText, style(large, white), mostRows = 1)
    check write().sizesOf == [large]
    speak(russian.readTranslations)
    check write().sizesOf == [small]
