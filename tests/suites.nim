## Suites of tests, of which the command line can choose some by their names, such as "the menus::".
## `tools/check.sh` builds one program with all tests, and each run of it does a part of them.

import std/os
import std/unittest except suite
export unittest except suite

let chosen = commandLineParams()

proc isChosen*(name: string): bool = chosen.len == 0 or name & "::" in chosen

template suite*(name: string; body: untyped) =
  ## As in `unittest`, but what a suite prepares for its tests is only done if it was chosen.
  if isChosen(name):
    unittest.suite(name):
      body
