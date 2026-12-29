## Suites of tests, of which the command line can choose some by their names, such as "the menus::".
## `tools/check.sh` builds one program with all tests, and each run of it does a part of them.

import std/[exitprocs, os]
import std/unittest except suite, test

export exitprocs
export unittest except suite, test

when defined(posix): import std/posix

const longestRun {.used.} = 30 * 60
  ## In seconds: far more than the tests of any file need, even on a busy computer.

let chosen = commandLineParams()

# A mistake can also lead to a loop without an end, and has to fail then.
when defined(posix):
  signal(SIGALRM, proc (number: cint) {.noconv.} =
    quit "FAILED: no end after " & $longestRun & " seconds")
  discard alarm(cint(longestRun))

proc isChosen*(name: string): bool = chosen.len == 0 or name & "::" in chosen

template suite*(name: string; body: untyped) =
  ## As in `unittest`, but what a suite prepares for its tests is only done if it was chosen.
  if isChosen(name):
    unittest.suite(name):
      body

template test*(name: string; body: untyped) =
  ## As in `unittest`, but a check in a routine that the test calls also lets it fail. There it only
  ## changes the result of the program, and the test would be reported as `[OK]`.
  unittest.test(name):
    let before = getProgramResult()
    setProgramResult(0)
    try: body
    finally:
      if getProgramResult() != 0: testStatusIMPL = TestStatus.FAILED
      else: setProgramResult(before)
