## What was called otherwise when older versions of the program saved a game.

const newNames = [("whim", "personality"), ("clubTune", "clubAdaptation"),
                  ("nationalTune", "nationalAdaptation")] ## none of the old ones is in use again

func currentName*(name: string): string =
  ## What the program calls a field now that has this name in a file.
  for (before, now) in newNames:
    if name == before: return now
  name
