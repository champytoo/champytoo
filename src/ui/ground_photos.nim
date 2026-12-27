## The photos of the grounds of clubs, which have the names of the clubs in short.

import std/[strutils, unicode]
import ../sim/clubs

const mostLetters = 8 ## of a file's name

func groundPhotos*(club: Club): array[2, string] =
  ## What the photo of a club's ground may be called. The first one that there is counts.
  func file(name: string): string =
    let short = name.replace('.', '_')
    short.runeSubStr(0, min(short.runeLen, mostLetters)) & ".pcx"
  [file(club.englishShortName.replace(' ', '_')), file(club.englishShortName.replace(" ", ""))]
