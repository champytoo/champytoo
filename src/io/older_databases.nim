## The databases of the versions for 1995/96 and 1996/97. They say almost the same as those for
## 1997/98, but partly under other names, and the players are in two files.

import databases

const
  olderPlayerFiles* = ["pldata1.db1", "pldata2.db1"] ## those in Britain, and those elsewhere
  otherNames = [("UK Long Name", "Long Name"), ("UK Short Name", "Short Name"),
    ("City or Area", "City"), ("Stadium Name", "Stadium"), ("Reputation", "Standard"),
    ("Home Text Col", "Home Col 1"), ("Home Back Col", "Home Col 2"),
    ("Away Text Col", "Away Col 1"), ("Away Back Col", "Away Col 2"),
    ("Last Division", "Last Div"), ("Last Position", "Last Pos"), # of teams
    ("Current Club", "Club"), ("Date of Birth", "Birth Date"), # of players
    ("Current Club", "M/Club"), ("National Job", "M/Int"), ("Date Joined", "Ap/Club"),
    ("Date Started", "Ap/Int"), ("Favoured Club", "Favoured"), ("Playing ?", "Playing"),
    ("Motivating Abil", "Ability"), ("Judgement", "Ability")] # of managers
    ## Each field that the files for 1997/98 have, and what it was called before.
  lackingTexts = ["UK description", "Date Joined", "Contract Ends"]
  lackingNumbers = ["Under 21", "B team ?", "Transfer Record", "Adaptability", "Board Conf.",
    "Reputation"] # of players, and only in 1995/96
    ## A number of 0 stands for one that nobody knows.

func readAnyDatabase*(data: string): Database =
  ## The database in the contents of a file of either version, with the names for 1997/98.
  result = data.readDatabase
  if not result.isOlder: return
  for (name, before) in otherNames: result.rename(before, name)
  for name in lackingTexts: result.supply(name, isText = true)
  for name in lackingNumbers: result.supply(name, isText = false)
