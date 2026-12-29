## Files with the texts of the game in another language, in the format of gettext (`.po`), which
## tools for translators know.

import std/[options, parseutils, strutils, tables]

type
  Entry = object
    context, text, plural: string
    others: seq[string] ## what the file has for it, one for each form of a word
  PluralRule = object
    ## Which form of a word goes with a number, as a formula in the way of C, such as `n != 1`.
    formula: string
  Translations* = object
    rule*: PluralRule
    texts: Table[string, seq[string]]

const
  contextEnd = "\x04" ## as gettext writes it between a context and a text
  usualRule = "n != 1"

func keyOf(text, context: string): string =
  if context == "": text else: context & contextEnd & text

type Formula = object
  ## A formula that is being worked out for a number.
  text: string
  place: int
  number: int

func take(formula: var Formula; sign: string): bool =
  ## Go over a sign, if it comes next.
  formula.place += formula.text.skipWhitespace(formula.place)
  result = formula.text.continuesWith(sign, formula.place)
  if result: formula.place += sign.len

func choose(formula: var Formula): int

func takeValue(formula: var Formula): int =
  ## A number, `n`, or something in parentheses.
  result = 0
  if formula.take("("):
    result = formula.choose
    if not formula.take(")"): raise newException(ValueError, "a `)` is missing")
  elif formula.take("!"): result = ord(formula.takeValue == 0)
  elif formula.take("n"): result = formula.number
  else:
    let length = formula.text.parseInt(result, formula.place)
    if length == 0: raise newException(ValueError, "nobody knows this formula: " & formula.text)
    formula.place += length

func takeRest(formula: var Formula): int =
  result = formula.takeValue
  while formula.take("%"): result = result mod max(1, formula.takeValue)

func compare(formula: var Formula): int =
  result = formula.takeRest
  if formula.take("=="): result = ord(result == formula.takeRest)
  elif formula.take("!="): result = ord(result != formula.takeRest)
  elif formula.take("<="): result = ord(result <= formula.takeRest)
  elif formula.take(">="): result = ord(result >= formula.takeRest)
  elif formula.take("<"): result = ord(result < formula.takeRest)
  elif formula.take(">"): result = ord(result > formula.takeRest)

func takeAll(formula: var Formula): int =
  ## Is all of it so? Each part is worked out, as the place moves on with that.
  result = formula.compare
  while formula.take("&&"):
    let next = formula.compare
    result = ord(result != 0 and next != 0)

func takeAny(formula: var Formula): int =
  result = formula.takeAll
  while formula.take("||"):
    let next = formula.takeAll
    result = ord(result != 0 or next != 0)

func choose(formula: var Formula): int =
  result = formula.takeAny
  if not formula.take("?"): return
  let one = formula.choose
  if not formula.take(":"): raise newException(ValueError, "a `:` is missing")
  let other = formula.choose
  result = if result != 0: one else: other

func form(rule: PluralRule; number: int): int =
  ## Which form goes with a number, from 0. Raises a `ValueError` if the formula makes no sense.
  var formula = Formula(text: if rule.formula == "": usualRule else: rule.formula,
                        number: abs(number))
  formula.choose

func unquote(line: string): string =
  ## What is between the quotation marks of a line.
  let (first, last) = (line.find('"'), line.rfind('"'))
  if last <= first: raise newException(ValueError, "a text without its end: " & line)
  line[first + 1 ..< last].multiReplace(("\\\\", "\\"),
                                        ("\\n", "\n"), ("\\t", "\t"), ("\\\"", "\""))

func readRule(header: string): PluralRule =
  for line in header.splitLines:
    if line.startsWith("Plural-Forms:"):
      let start = line.find("plural=")
      if start >= 0:
        result = PluralRule(formula: line[start + "plural=".len .. ^1].strip(chars = {' ', ';'}))
        discard result.form(1) # so that a mistake in it is found now, and not during the game
        return
  PluralRule()

func add(translations: var Translations; entry: Entry) =
  ## Texts that nobody has translated yet stay in English.
  if entry.others.len == 0 or "" in entry.others: return
  if entry.text == "": translations.rule = entry.others[0].readRule
  else: translations.texts[keyOf(entry.text, entry.context)] = entry.others

func readTranslations*(contents: string): Translations =
  ## Read a file. A text can go on for several lines. What a program was not sure about, and what is
  ## no longer in the game, does not count.
  type Part = enum context, text, plural, other
  result = Translations()
  var (entry, part, isUnsure) = (Entry(), text, false)
  template finish() =
    if not isUnsure: result.add entry
    (entry, part, isUnsure) = (Entry(), text, false)
  for line in contents.splitLines:
    if line.startsWith("#"):
      if entry.others.len > 0: finish()
      if line.startsWith("#,") and "fuzzy" in line: isUnsure = true
      continue
    if line.strip == "": continue
    if (line.startsWith("msgctxt") or line.startsWith("msgid ")) and entry.others.len > 0: finish()
    if line.startsWith("msgctxt"): part = context
    elif line.startsWith("msgid_plural"): part = plural
    elif line.startsWith("msgid"): part = text
    elif line.startsWith("msgstr"):
      part = other
      entry.others.add ""
    let words = line.unquote
    case part
    of context: entry.context.add words
    of text: entry.text.add words
    of plural: entry.plural.add words
    of other: entry.others[^1].add words
  finish()

func find*(translations: Translations; text, context: string; number = none(int)): string =
  ## A text in the other language, or itself if it is not translated. With a number, the form of the
  ## words that goes with it; it is empty if there is none.
  let key = keyOf(text, context)
  if key notin translations.texts: return if number.isSome: "" else: text
  let forms {.cursor.} = translations.texts[key]
  if number.isNone: forms[0]
  else: forms[clamp(translations.rule.form(number.get), 0, forms.high)]
