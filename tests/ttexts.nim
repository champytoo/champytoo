## The letters of the original's files, and those that only the port knows.
##
## Needs nothing of the original.

import io/[hall_of_fame_file, texts]
import sim/managers/manager_tables
import suites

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
