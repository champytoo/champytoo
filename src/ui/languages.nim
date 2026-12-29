## The language in which the game speaks. The code has every text in English, and marks it:
##
##     tr"Done"
##     tr("{name} will be out for {time}.", name = player.fullName, time = days.describeAbsence)
##     trCount(matches, "{count} match", "{count} matches")
##
## Say whole sentences, as other languages have another order of words. Words that mean two things
## get a `context`, which tells translators which one it is. What is marked is looked up in the
## language chosen, and `tools/texts.nim` lists it for translators.

import std/[macros, options, strutils]
import ../io/translations

type
  Text* = distinct string ## in English, in a list for example. `tr` translates it when it is shown.
  ListedText* = object
    ## What translators are asked for.
    text*, plural*, context*: string
    place*: string ## the module that says it

var listed {.compileTime.}: seq[ListedText]
var spoken: Translations ## with nothing in it for English

proc speak*(translations: Translations) =
  ## Use another language from now on. Only the thread that makes the pages may ask for that.
  spoken = translations

func isTranslated*(): bool =
  ## Is the language another one than English?
  {.cast(noSideEffect), cast(gcsafe).}: spoken != Translations()

func lookUp(text, context: string; number = none(int)): string =
  ## A text in the language spoken. `tr` and the others below call this.
  {.cast(noSideEffect), cast(gcsafe).}: spoken.find(text, context, number)

func fill(text: string; values: openArray[(string, string)]): string =
  ## A text with values in the place of their names in braces.
  result = newStringOfCap(text.len)
  var place = 0
  while place < text.len:
    let ending = if text[place] == '{': text.find('}', place) else: -1
    if ending < 0:
      result.add text[place]
      inc place
      continue
    let name = text[place + 1 ..< ending]
    var value = "{" & name & "}"
    for (known, its) in values:
      if known == name: value = its
    result.add value
    place = ending + 1

func namesIn(text: string): seq[string] =
  ## What a text has in braces.
  result = @[]
  for part in text.split('{')[1 .. ^1]: result.add part.split('}')[0]

proc note(node: NimNode; text: string; plural = ""; context = "") {.compileTime.} =
  ## Remember a text, unless there is nothing in it, as in the name of no injury at all.
  if text == "": return
  let file = node.lineInfoObj.filename
  let start = file.rfind("/src/")
  listed.add ListedText(text: text, plural: plural, context: context,
                        place: file[start + 1 .. ^1])

proc listTexts*(): seq[ListedText] {.compileTime.} = listed
  ## All that the modules compiled so far say.

proc splitValues(values: NimNode): tuple[context: string; pairs: NimNode] {.compileTime.} =
  ## The context apart from the values, which become pairs of a name and a text.
  result = ("", newNimNode(nnkBracket))
  for value in values:
    value.expectKind nnkExprEqExpr
    if value[0].eqIdent("context"): result.context = value[1].strVal
    else: result.pairs.add newTree(nnkTupleConstr, newLit($value[0]), newCall(bindSym"$", value[1]))

proc check(text: string; values, place: NimNode) {.compileTime.} =
  ## Each name in braces needs a value, and each value a place.
  let wanted = text.namesIn
  var given: seq[string]
  for value in values: given.add value[0].strVal
  for name in wanted:
    if name notin given: error("nothing is given for {" & name & "}", place)
  for name in given:
    if name notin wanted: error("the text has no {" & name & "}", place)

macro tr*(text: static string; values: varargs[untyped]): string =
  ## A text in the language spoken, with values for the names in braces.
  let (context, pairs) = values.splitValues
  text.check(pairs, values)
  values.note(text, context = context)
  let found = newCall(bindSym"lookUp", newLit(text), newLit(context))
  if pairs.len == 0: found else: newCall(bindSym"fill", found, pairs)

func chooseForm(number: int; one, many, context: string): string =
  ## The words for a number of things. Languages have up to six forms, English only two.
  result = lookUp(one, context, some(number))
  if result == "": result = if number == 1: one else: many

macro trCount*(number: int; one, many: static string; values: varargs[untyped]): string =
  ## The same for so many of something, which the text can call `{count}`.
  let (context, pairs) = values.splitValues
  let count = genSym(nskLet, "count")
  if "count" in many.namesIn:
    pairs.add newTree(nnkTupleConstr, newLit("count"), newCall(bindSym"$", count))
  many.check(pairs, values)
  number.note(one, many, context)
  let form = newCall(bindSym"chooseForm", count, newLit(one), newLit(many), newLit(context))
  let filled = newCall(bindSym"fill", form, pairs)
  quote do:
    block:
      let `count` = `number`
      `filled`

proc joinParts(text: NimNode): string {.compileTime.} =
  ## A text that may go on for several lines, with `&` between them.
  if text.kind == nnkInfix: return text[1].joinParts & text[2].joinParts
  text.expectKind {nnkStrLit, nnkRStrLit}
  text.strVal

macro english*(text: untyped): Text =
  ## A text that `tr` translates later.
  text.note(text.joinParts)
  newCall(bindSym"Text", newLit(text.joinParts))

func tr*(text: Text): string = lookUp(string(text), "")

macro noteNames(value: typed; names: static seq[string]) =
  for name in names: value.note(name)
  newStmtList()

template trOneOf*(text: string; texts: static seq[string]): string =
  ## One of some texts that are not in the code, but in a file that the compiler reads.
  noteNames(text, texts)
  lookUp(text, "")

template trName*(value: untyped): string =
  ## What a value of an enum is called.
  block:
    const names = static:
      var all: seq[string]
      for each in low(typeof(value)) .. high(typeof(value)): all.add $each
      all
    noteNames(value, names)
    lookUp($value, "")
