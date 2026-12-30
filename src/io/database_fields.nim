## What each field of the databases can have in it, for changing them. The files for 1996/97 call
## some fields something else.

import std/[options, sequtils, strutils, tables]
import databases, official_databases

type
  DatabaseKind* = enum
    teamRecords = "Teams", playerRecords = "Players", managerRecords = "Managers"
  FieldKind* = enum
    freeText, date, month, wholeNumber
    oneOf ## a few words
    anyDivision, anyCountry, anyClub
    countryOrContinent ## where a club is, or in what part of the world a country is
  FieldRule* = object
    case kind*: FieldKind
    of wholeNumber: numbers*: Slice[int]
    of oneOf: words*: seq[string]
    else: discard

const
  notSet* = -1 ## a number that is not known; for a potential, that of a great talent
  (abilityField*, potentialField*) = ("Ability", "Potential") ## of a player
  (bigOccasionField*, ageField*) = ("Big-Occasion", "Age")
  teamNameFields* = ["UK Long Name", "Long Name", "UK Short Name", "Short Name"]
  drawnOfManager = ["Ability", "Motivating Abil", "Judgement", "Reputation"]
  skills* = 0 .. 20
  levels = 0 .. 200
  fits* = 0 .. 2 ## not at all, or he can play there, or it is his own place
  answers* = 0 .. 1
  numberFields = {
    "Developed": 0 .. 3, "EEC Member": answers, "Under 21": answers, "B team ?": answers,
    "Essential": answers, "Playing ?": answers, "Playing": answers, "Following": 0 .. 128,
    "Blend": skills, "League Std": skills, "Standard": skills, "Board Conf.": 0 .. 100,
    "Goalkeeper": fits, "Sweeper": fits, "Defence": fits, "Anchor": fits, "Midfield": fits,
    "Support": fits, "Attack": fits, "Right Sided": fits, "Left Sided": fits, "Central": fits,
    "Ability": levels, "Potential": notSet .. levels.b, "Motivating Abil": levels,
    "Judgement": levels, "Adaptability": skills, "Aggression": skills, "Big-Occasion": skills,
    "Character": skills, "Consistency": skills, "Creativity": skills, "Determination": skills,
    "Dirtyness": skills, "Dribbling": skills, "Flair": skills, "Heading": skills,
    "Influence": skills, "Inj Prone": skills, "Marking": skills, "Off the ball": skills,
    "Pace": skills, "Passing": skills, "Positioning": skills, "Set Pieces": skills,
    "Shooting": skills, "Stamina": skills, "Strength": skills, "Tackling": skills,
    "Technique": skills}.toTable
  textFields = {
    "Date of Birth": date, "Birth Date": date, "Date Joined": month, "Contract Ends": month,
    "Date Started": month, "Ap/Club": month, "Ap/Int": month, "Division": anyDivision,
    "Last Division": anyDivision, "Last Div": anyDivision, "Current Club": anyClub,
    "Club": anyClub, "M/Club": anyClub, "Favoured Club": anyClub, "Favoured": anyClub,
    "National Job": anyCountry, "M/Int": anyCountry}.toTable
  otherLanguages = ["Ita ", "Ger ", "Spa ", "Fre ", "Por ", "Dut ", "Italian ", "French ",
                    "Portuguese "] ## The names and genders in these are not used.
  colorFields* = ["Home Text Col", "Home Back Col", "Away Text Col", "Away Back Col",
                  "Home Col 1", "Home Col 2", "Away Col 1", "Away Col 2"]

func listFields*(database: Database): seq[string] =
  ## The fields that the player can change.
  result = @[]
  for field in database.fields:
    if field != uniqueNumber and not otherLanguages.anyIt(field.startsWith(it)): result.add field

func ruleOf*(database: Database; kind: DatabaseKind; field: string): FieldRule =
  ## What can be in a field.
  func choice(words: openArray[string]): FieldRule = FieldRule(kind: oneOf, words: @words)
  if field == "Formation": choice(formations)
  elif field == "Style": choice(styleWords.mapIt(it[0]))
  elif field == "Region": choice(regions)
  elif field in colorFields: choice(colorWords.mapIt(it[0]))
  elif field == "Nation":
    if kind == teamRecords: FieldRule(kind: countryOrContinent) else: FieldRule(kind: anyCountry)
  elif database.isText(field): FieldRule(kind: textFields.getOrDefault(field, freeText))
  elif field == "Reputation":
    FieldRule(kind: wholeNumber, numbers: if kind == teamRecords: skills else: levels)
  else:
    let most = database.mostNumber(field)
    let numbers = numberFields.getOrDefault(field, 0 .. most)
    FieldRule(kind: wholeNumber, numbers: numbers.a .. min(numbers.b, most))

func canBeUnknown*(database: Database; kind: DatabaseKind; field: string): bool =
  ## Does a new game make up a number if there is a 0?
  case kind
  of teamRecords: false
  of playerRecords:
    let rule = database.ruleOf(kind, field)
    field in [abilityField, potentialField] or rule.kind == wholeNumber and rule.numbers == skills
  of managerRecords: field in drawnOfManager

func isValid*(rule: FieldRule; text: string): bool =
  ## Can this be typed into a field with such a rule? Nothing always can.
  if text == "": return true
  case rule.kind
  of date: text.toDate.isSome
  of month: text.toMonth.isSome
  of wholeNumber:
    text.len <= 10 and text.allCharsInSet(Digits + {'-'}) and
      (try: text.parseInt in rule.numbers except ValueError: false)
  of freeText, oneOf, anyDivision, anyCountry, anyClub, countryOrContinent: true

func show*(database: Database; row: int; field: string): string =
  ## What a record has in a field.
  if database.isText(field): database.text(row, field)
  else: $database.number(row, field).get(notSet)

func fill*(database: var Database; row: int; field, text: string) =
  ## Write what the player has typed or chosen, which is valid.
  if database.isText(field): database.write(row, field, text)
  else:
    let number = if text == "": 0 else: text.parseInt
    database.write(row, field, if number == notSet: none(int) else: some(number))
