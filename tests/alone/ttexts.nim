## Letters, names, news and other languages.

import std/[options, sequtils, sets, strutils]
import helpers/suites
import io/[comments_file, game_files, hall_of_fame_file, texts, translations]
import play/matches/match_show
import sim/[games, lists, players]
import sim/managers/manager_tables
import sim/matches/matches
import sim/players/reports
import ui/[languages, lettering, names, page, page_parts, player_news, wording]

# --- Letters ---
# The letters of the original's files, and those that only ChampyToo knows.

suite "the texts of the original's files":
  test "come out as they went in":
    var all = ""
    for letter in ' ' .. '\xFF': all.add letter
    check all.decode.encode == all
    check "Ein Tor für Štefan, € 5".encode.decode == "Ein Tor für Štefan, € 5"
    check "\x8A\xF0".decode == "Šð"

  test "have no room for the letters of all languages":
    check "Örn".canEncode
    for text in ["Łódź", "Αθήνα", "Москва"]:
      check not text.canEncode
      expect ValueError: discard text.encode

  test "leave the best managers their names, also in letters that the original does not have":
    let best = @[BestManager(name: "Łukasz Żółć", club: "Динамо", points: 7),
                 BestManager(name: "Örn", club: "Þór", points: 5)]
    check best.toFile.readBestManagers == best
    var ofOriginal = best[1 .. 1].toFile
    ofOriginal[0 .. 3] = "\xD6rn\0"
    ofOriginal[80 .. 84] = "\xDE\xF3r\0\0"
    check ofOriginal.readBestManagers == best[1 .. 1]

# --- Names ---
# How people, countries and numbers are named, also when they are not as the original has them.

suite "names in a team":
  test "are there even without a first name":
    var report = MatchReport()
    for (shirt, first, second) in [(1, "", "Akhmedov"), (2, "Radislav", "Akhmedov"),
                                   (3, "Vadim", "Addukhov")]:
      report.match.teams[homeSide].appearances[shirt].wearer = some(PlayerId(shirt))
      report.names[homeSide][shirt] = ReportedName(firstName: first, secondName: second)
    check report.nameWearer(homeSide, 1) == "Akhmedov"
    check report.nameWearer(homeSide, 2) == "R.Akhmedov"
    check report.nameWearer(homeSide, 3) == "Addukhov"

suite "the code of a country":
  test "has three whole letters, or fewer when its name is shorter":
    for (name, code) in {"England": "(Eng)", "Česko": "(Čes)", "Åland": "(Åla)", "U": "(U)",
                         "": "()"}:
      var game = Game()
      game.clubs.add Club(englishShortName: name, nation: some(ClubId(0)))
      check game.countryCode(ClubId(0)) == code

  test "is empty for a club without a country":
    var game = Game()
    game.clubs.add Club(englishShortName: "Nowhere")
    check game.countryCode(ClubId(0)) == ""

suite "a number in words":
  test "is in digits when it is too large for words, or negative":
    check spell(99) == "ninety-nine"
    check spell(100) == "100"
    check spell(-1) == "-1"

# --- News ---
# What the pages of news say about players.

const
  (hurst, rotherham) = (PlayerId(0), ClubId(0))
  wellSettled = 80 ## with ten less, as for somebody who is listed, he would only be unhappy

func gameWith(status: TransferStatus): Game =
  ## A club with one player, who is left out of the side.
  result = Game()
  result.clubs.items = @[Club(englishLongName: "Rotherham United")]
  result.players.items = @[Player(firstName: "Paul", secondName: "Hurst", club: some(rotherham),
                                  settled: wellSettled, transferStatus: status)]

func ask(kind: ReportKind; status: TransferStatus): string =
  gameWith(status).write(Report(kind: kind, player: hurst, team: rotherham,
                                complaint: wantsToPlay)).text

suite "what players ask for":
  test "has the same reason, whether they have to be listed or not":
    const reason = "He is angry at being left out of the side."
    check reason in ask(asksToLeave, undecided)
    check reason in ask(hasToBeListed, wantsToGo)
  test "counts somebody who is listed as less settled on their own page":
    check gameWith(undecided).players[hurst].summarizeComplaint(wantsToPlay) !=
      gameWith(wantsToGo).players[hurst].summarizeComplaint(wantsToPlay)

# --- Languages ---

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
      if not text.place.endsWith("ttexts.nim"): continue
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
    check readEnglish.readLines.filterIt(it.number == 600) == own
    speak(russian.readTranslations)
    check readEnglish.readLines.filterIt(it.number == 600) == own

  test "are those of the program for what the player's files have no words for":
    let (lines, ours) = (readEnglish.readLines, ownCommentary.readComments)
    check lines.mapIt(it.number).toHashSet == ours.mapIt(it.number).toHashSet
    for number in [455, 601]:
      check lines.filterIt(it.number == number) == ours.filterIt(it.number == number)

  test "are those for a plain goal, if the player's files know no other kinds":
    let lines = readEnglish.readLines
    for number in [606, 607]:
      check lines.filterIt(it.number == number).mapIt(it.text) ==
        @["Goal for {1} !!|And {2} is beaten"]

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
