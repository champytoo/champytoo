## The qualifiers for the World Cup of 1998 as they really stood in July 1997, when the game begins:
## the tables, and the matches that were left.

type
  KnownStanding = tuple[country: string, played, won, drawn, lost, scored, conceded: int]
  KnownMatch = tuple[home, away: string, day, month: int]

const
  yearOfTables* = 1997
  tablesOf1997*: seq[seq[KnownStanding]] = @[
    @[
      ("Denmark", 5, 4, 1, 0, 11, 2),
      ("Greece", 6, 3, 1, 2, 8, 4),
      ("Croatia", 5, 2, 3, 0, 10, 6),
      ("Bosnia", 5, 1, 0, 4, 3, 11),
      ("Slovenia", 5, 0, 1, 4, 4, 13)],
    @[
      ("Italy", 6, 5, 1, 0, 11, 1),
      ("England", 6, 5, 0, 1, 11, 2),
      ("Poland", 6, 2, 1, 3, 7, 9),
      ("Georgia", 5, 1, 0, 4, 3, 9),
      ("Moldova", 5, 0, 0, 5, 2, 13)],
    @[
      ("Norway", 5, 3, 2, 0, 11, 2),
      ("Hungary", 5, 2, 1, 2, 5, 5),
      ("Finland", 5, 2, 1, 2, 8, 6),
      ("Switzerland", 4, 2, 0, 2, 4, 4),
      ("Azerbaijan", 5, 1, 0, 4, 2, 13)],
    @[
      ("Scotland", 8, 5, 2, 1, 9, 2),
      ("Austria", 6, 4, 1, 1, 8, 4),
      ("Sweden", 6, 4, 0, 2, 12, 7),
      ("Latvia", 7, 2, 1, 4, 9, 11),
      ("Estonia", 7, 1, 1, 5, 4, 11),
      ("Bielorussia", 6, 1, 1, 4, 3, 10)],
    @[
      ("Russia", 6, 4, 2, 0, 15, 2),
      ("Israel", 7, 4, 1, 2, 9, 6),
      ("Bulgaria", 5, 4, 0, 1, 14, 5),
      ("Cyprus", 6, 1, 1, 4, 5, 14),
      ("Luxembourg", 6, 0, 0, 6, 1, 17)],
    @[
      ("Spain", 8, 6, 2, 0, 21, 4),
      ("Yugoslavia", 8, 6, 1, 1, 23, 6),
      ("Slovakia", 6, 4, 0, 2, 14, 7),
      ("Czech Republic", 5, 1, 1, 3, 7, 4),
      ("Faroe Islands", 7, 2, 0, 5, 9, 24),
      ("Malta", 8, 0, 0, 8, 2, 31)],
    @[
      ("Holland", 6, 5, 0, 1, 23, 3),
      ("Belgium", 6, 5, 0, 1, 16, 6),
      ("Turkey", 5, 2, 1, 2, 10, 5),
      ("Wales", 6, 2, 1, 3, 14, 12),
      ("San Marino", 7, 0, 0, 7, 0, 37)],
    @[
      ("Romania", 6, 6, 0, 0, 20, 0),
      ("Macedonia", 7, 4, 1, 2, 19, 10),
      ("Lithuania", 6, 3, 1, 2, 6, 5),
      ("Eire", 6, 3, 1, 2, 15, 4),
      ("Iceland", 6, 0, 3, 3, 1, 8),
      ("Liechtenstein", 7, 0, 0, 7, 2, 35)],
    @[
      ("Ukraine", 8, 4, 2, 2, 7, 6),
      ("Germany", 6, 3, 3, 0, 11, 4),
      ("Portugal", 7, 3, 3, 1, 7, 2),
      ("Northern Ireland", 7, 1, 4, 2, 5, 5),
      ("Armenia", 6, 0, 5, 1, 4, 8),
      ("Albania", 6, 0, 1, 5, 3, 12)]]

  matchesOf1997*: seq[KnownMatch] = @[
    ("Bosnia", "Denmark", 20, 8), ("Croatia", "Bosnia", 6, 9), ("Slovenia", "Greece", 6, 9),
    ("Denmark", "Croatia", 10, 9), ("Bosnia", "Slovenia", 10, 9), ("Greece", "Denmark", 11, 10),
    ("Slovenia", "Croatia", 11, 10), ("England", "Moldova", 10, 9), ("Georgia", "Italy", 10, 9),
    ("Moldova", "Georgia", 24, 9), ("Moldova", "Poland", 7, 10), ("Italy", "England", 11, 10),
    ("Georgia", "Poland", 11, 10), ("Finland", "Norway", 20, 8), ("Hungary", "Switzerland", 20, 8),
    ("Switzerland", "Finland", 6, 9), ("Azerbaijan", "Norway", 6, 9),
    ("Hungary", "Azerbaijan", 10, 9), ("Norway", "Switzerland", 10, 9),
    ("Finland", "Hungary", 11, 10), ("Switzerland", "Azerbaijan", 11, 10),
    ("Estonia", "Austria", 20, 8), ("Bielorussia", "Sweden", 20, 8), ("Austria", "Sweden", 6, 9),
    ("Scotland", "Bielorussia", 6, 9), ("Latvia", "Estonia", 6, 9), ("Sweden", "Latvia", 10, 9),
    ("Bielorussia", "Austria", 10, 9), ("Austria", "Bielorussia", 11, 10),
    ("Scotland", "Latvia", 11, 10), ("Sweden", "Estonia", 11, 10), ("Bulgaria", "Israel", 20, 8),
    ("Luxembourg", "Cyprus", 7, 9), ("Bulgaria", "Russia", 10, 9), ("Cyprus", "Luxembourg", 11, 10),
    ("Russia", "Bulgaria", 11, 10), ("Czech Republic", "Faroe Islands", 20, 8),
    ("Slovakia", "Czech Republic", 24, 8), ("Faroe Islands", "Czech Republic", 6, 9),
    ("Slovakia", "Yugoslavia", 10, 9), ("Malta", "Czech Republic", 24, 9),
    ("Slovakia", "Spain", 24, 9), ("Malta", "Yugoslavia", 11, 10),
    ("Spain", "Faroe Islands", 11, 10), ("Czech Republic", "Slovakia", 11, 10),
    ("Turkey", "Wales", 20, 8), ("Holland", "Belgium", 6, 9), ("San Marino", "Turkey", 10, 9),
    ("Belgium", "Wales", 11, 10), ("Holland", "Turkey", 11, 10),
    ("Liechtenstein", "Iceland", 19, 8), ("Eire", "Lithuania", 20, 8),
    ("Romania", "Macedonia", 20, 8), ("Iceland", "Eire", 6, 9), ("Liechtenstein", "Romania", 6, 9),
    ("Lithuania", "Macedonia", 6, 9), ("Romania", "Iceland", 10, 9), ("Lithuania", "Eire", 10, 9),
    ("Iceland", "Liechtenstein", 11, 10), ("Eire", "Romania", 11, 10),
    ("Macedonia", "Lithuania", 11, 10), ("Northern Ireland", "Germany", 20, 8),
    ("Portugal", "Armenia", 20, 8), ("Ukraine", "Albania", 20, 8), ("Germany", "Portugal", 6, 9),
    ("Armenia", "Albania", 6, 9), ("Albania", "Northern Ireland", 10, 9),
    ("Germany", "Armenia", 10, 9), ("Germany", "Albania", 11, 10),
    ("Portugal", "Northern Ireland", 11, 10), ("Armenia", "Ukraine", 11, 10)]

func points*(standing: KnownStanding; hasExtraPoints: bool): int =
  ## The original gave the Czech Republic three too many, as if it had won another match.
  3 * standing.won + standing.drawn +
    (if hasExtraPoints and standing.country == "Czech Republic": 3 else: 0)
