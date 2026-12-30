## A whole folder of files for ChampyToo to play with that has nothing of the original.

import std/[os, sequtils, strutils, tables]
import made_up_names, made_up_people, made_up_teams
import io/[bytes, hall_of_fame_file, texts]
import sim/random
import sim/managers/manager_tables

# --- Made up letters ---
# The fonts of the invented game. Their letters are made of strokes, like those of a clock.

type
  Stroke = enum
    ## Lines between the corners and the middle of a letter, clockwise from the top.
    top = 'a', upperRight = 'b', lowerRight = 'c', bottom = 'd', lowerLeft = 'e', upperLeft = 'f'
    middle = 'g', upperMast = 'h', lowerMast = 'i', risingUp = 'j', fallingUp = 'k'
    risingDown = 'l', fallingDown = 'm'

const
  letterStrokes = {
    'A': "abcefg", 'B': "abcdhig", 'C': "adef", 'D': "abcdhi", 'E': "adefg", 'F': "aefg",
    'G': "acdefg", 'H': "bcefg", 'I': "adhi", 'J': "bcde", 'K': "efjm", 'L': "def",
    'M': "bcefjk", 'N': "bcefkm", 'O': "abcdef", 'P': "abefg", 'Q': "abcdefm", 'R': "abefgm",
    'S': "acdfg", 'T': "ahi", 'U': "bcdef", 'V': "efjl", 'W': "bceflm", 'X': "jklm",
    'Y': "jki", 'Z': "adjl", '0': "abcdef", '1': "bc", '2': "abdeg", '3': "abcdg", '4': "bcfg",
    '5': "acdfg", '6': "acdefg", '7': "abc", '8': "abcdefg", '9': "abcdfg", '-': "g", '+': "ghi",
    '/': "jl", '*': "ghijklm", '\'': "h", '"': "bh", '(': "jm", ')': "kl", '<': "jm",
    '>': "kl", '?': "abgi", '!': "h", '%': "jlfc", '&': "adefgm", '=': "dg", '_': "d",
    ',': "l", '.': "", ':': "", ';': "l", '#': "bcefgd"}.toTable
  firstCode = 32
  lastCode = 255
  (heightAt, firstCodeAt, lastCodeAt, widthsAt) = (0x58, 0x5F, 0x60, 0x76)
  entrySize = 4 ## of a letter in the table there: its width and where its columns begin
  columnWidth = 8
  narrow = {' ', '.', ',', ':', ';', '!', '\''}

type Shape = object
  ## Where the strokes of a letter are.
  left, center, right, top, middle, bottom: int

func ends(shape: Shape; stroke: Stroke): array[4, int] =
  ## Where a stroke begins and ends, across and down.
  case stroke
  of top: [shape.left, shape.top, shape.right, shape.top]
  of upperRight: [shape.right, shape.top, shape.right, shape.middle]
  of lowerRight: [shape.right, shape.middle, shape.right, shape.bottom]
  of bottom: [shape.left, shape.bottom, shape.right, shape.bottom]
  of lowerLeft: [shape.left, shape.middle, shape.left, shape.bottom]
  of upperLeft: [shape.left, shape.top, shape.left, shape.middle]
  of middle: [shape.left, shape.middle, shape.right, shape.middle]
  of upperMast: [shape.center, shape.top, shape.center, shape.middle]
  of lowerMast: [shape.center, shape.middle, shape.center, shape.bottom]
  of risingUp: [shape.center, shape.middle, shape.right, shape.top]
  of fallingUp: [shape.left, shape.top, shape.center, shape.middle]
  of risingDown: [shape.left, shape.bottom, shape.center, shape.middle]
  of fallingDown: [shape.center, shape.middle, shape.right, shape.bottom]

func pixelsOf(letter: char; width, rise, capital: int): seq[(int, int)] =
  ## The points of a letter. Small ones are lower than capitals, and have the same strokes. Those
  ## beyond ASCII are all boxes.
  let start = if letter in LowercaseLetters: rise + capital div 4 else: rise
  let shape = Shape(right: width - 2, center: (width - 2) div 2, top: start,
                    middle: (start + rise + capital - 1) div 2, bottom: rise + capital - 1)
  result = if letter in {'.', ':', '!', ';'}: @[(0, shape.bottom)] else: @[]
  if letter in {':', ';'}: result.add (0, shape.middle)
  for mark in letterStrokes.getOrDefault(letter.toUpperAscii, if letter > '~': "abcdef" else: ""):
    let ends = shape.ends(Stroke(mark))
    let steps = max(abs(ends[2] - ends[0]), abs(ends[3] - ends[1]))
    for step in 0 .. steps:
      let part = max(steps, 1)
      result.add (ends[0] + (ends[2] - ends[0]) * step div part,
                  ends[1] + (ends[3] - ends[1]) * step div part)

func toColumns(pixels: seq[(int, int)]; width, height: int): string =
  ## A letter as the file has it: columns of eight pixels, a byte for each row of them.
  result = '\0'.repeat((width + columnWidth - 1) div columnWidth * height)
  for (x, y) in pixels:
    let at = x div columnWidth * height + y
    result[at] = char(ord(result[at]) or 0x80 shr (x mod columnWidth))

func makeFont*(rise, capital: int): string =
  ## A `.FNT` file whose capitals are so high, with so much room above them.
  let height = rise + capital + rise
  result = '\0'.repeat(widthsAt + (lastCode - firstCode + 1) * entrySize)
  result.write heightAt, uint16(height)
  result.write firstCodeAt, uint8(firstCode)
  result.write lastCodeAt, uint8(lastCode)
  for code in firstCode .. lastCode:
    let letter = char(code)
    let width = if letter in narrow: capital div 3 + 1 else: capital * 2 div 3 + 1
    let entry = widthsAt + entrySize * (code - firstCode)
    result.write entry, uint16(width)
    result.write entry + 2, uint16(result.len)
    result.add letter.pixelsOf(width, rise, capital).toColumns(width, height)

# --- Made up pictures ---
# The pictures of the invented game: plain slopes of color, and a pitch with its lines.

const
  (width, height) = (640, 480) ## of a page
  headerSize = 128
  start = "\x0A\5\1\x08" ## of every such file with 256 colors
  colorsFollow = '\x0C'
  (edgesAt, planesAt, rowSizeAt) = (4, 65, 66)
  mostRepeats = 0x3F
  repeatMark = 0xC0
  shades = 32

func pack(row: string): string =
  ## Say of equal pixels only how many there are.
  result = ""
  var at = 0
  while at < row.len:
    var count = 1
    while at + count < row.len and count < mostRepeats and row[at + count] == row[at]: inc count
    result.add char(repeatMark + count) & row[at]
    at += count

func makePhoto*(red, green, blue: int): string =
  ## A `.PCX` file that is darkest at the top.
  result = start & '\0'.repeat(headerSize - start.len)
  for (edge, value) in [(2, width - 1), (3, height - 1)]:
    result.write edgesAt + 2 * edge, uint16(value)
  result.write planesAt, 1'u8
  result.write rowSizeAt, uint16(width)
  for y in 0 ..< height: result.add char(y * shades div height).repeat(width).pack
  result.add colorsFollow
  for shade in 0 .. 255:
    for part in [red, green, blue]: result.add char(part * min(shade, shades) div shades)

func makePitch*(): string =
  ## `PITCH.GFX`, which goes behind the tactics.
  const (across, down, border, green, white) = (400, 300, 10, '\x95', '\x81')
  result = '\0'.repeat(6)
  result.write 0, uint16(across)
  result.write 2, uint16(down)
  result.write 4, 8'u16
  for y in 0 ..< down:
    for x in 0 ..< across:
      let isLine = x in [border, across - border] or y in [border, down div 2, down - border]
      result.add(if isLine: white else: green)

# --- Made up texts ---
# The files of the invented game that are no databases: more names, careers, comments and the
# best managers.

const
  extraNames = 70
    ## Of each country. The original counts the comments among the names, and a list of names begins
    ## at a place by chance, up to 32767. With so many names that is the same person without them.
  careerOdds = 4 ## The past of one player in so many is known.
  lostYears = 10 ## In one career of so many the last year is missing.
  (noMore, noYear) = ('\xFF', '\0')
  commentNumbers = [
    0..5, 100..107, 200..207, 300..317, 400..424, 430..470, 500..505, 550..552, 600..607,
    650..651, 700..710, 800..805, 900..911, 1000..1005, 1100..1110, 1200..1206, 1300..1300,
    1400..1400, 1500..1500, 1600..1600, 1700..1700, 1800..1800, 1900..1900, 2000..2000]
    ## Of all that `src/ui/comments.nim` or whoever shows a match may look for.
  goals = 600 .. 607
  shortNews = ["The ball goes to <T>", "<T> is in the middle of it", "And now <T>"]

func makeExtraNames*(maker: var NameMaker; teams: TeamList): string =
  ## `EXNMES.TXT`: names for players who are made up later.
  result = ""
  for country in teams.countries:
    result.add country.name.toUpperAscii & "\r\n"
    for _ in 1 .. extraNames:
      let name = maker.makePerson
      result.add name.family & "," & name.first & "\r\n"

func sized(text: string): string = char(text.len) & text.encode

func toCareer(player: Person; random: var Random): string =
  ## The last five years, all at the same club, with the matches and goals of each.
  result = sized(player.family & "," & player.first) & player.country.sized &
    player.birthday.sized & char(player.caps) & char(player.goals)
  let lacksYear = random.isOneIn(lostYears)
  for year in 92 .. 96:
    result.add(if lacksYear and year == 96: noYear else: char(year))
    result.add player.club.sized & char(random.below(40)) & char(random.below(12))
  result.add noMore

func makeCareers*(players: seq[Person]; random: var Random): string =
  ## `PLHIST98.BIN`.
  var careers: seq[string]
  for player in players:
    if random.isOneIn(careerOdds): careers.add player.toCareer(random)
  result = '\0'.repeat(sizeof(int16))
  result.write 0, int16(careers.len)
  result.add careers.join

func makeComments*(): string =
  ## `ENG_MTCH.TXT`: two lines for each thing that can happen, one of them in two parts.
  var lines = @["Notes for writers, which are not shown"]
  for numbers in commentNumbers:
    for number in numbers:
      let text = if number in goals: "Goal for <T>" else: shortNews[number mod shortNews.len]
      for (pause, ending) in [('A', ""), ('B', "|what a day")]:
        lines.add '"' & ($number).align(4, '0') & pause & text & ending & '"'
  lines.join("\r\n")

func makeHall*(maker: var NameMaker; teams: TeamList): string =
  ## `HISCORES.BIN`.
  const (count, step) = (30, 100)
  let clubs = teams.clubs.filterIt(it.isInLeague)
  var best: seq[BestManager]
  for number in 0 ..< count:
    let name = maker.makePerson
    best.add BestManager(name: name.first & " " & name.family,
                         club: maker.random.pick(clubs).shortName, points: step * (count - number))
  best.toFile

# --- Invented game ---
# All files together. The same number always makes the same ones.

const
  letterSizes = [(2, 9), (3, 10), (4, 12), (5, 14), (6, 17), (9, 17), (9, 17)]
    ## The room above the capitals and their height, as ChampyToo expects them.
  photos = {1 .. 48} - {43}
    ## The game takes any, and does without one that is missing.
  summerPhotos = 49 ## for the months of a tournament
  noteFile = "INVENTED.TXT"
  markFactor = 0x01000193'u32 ## that of the checksum called FNV-1a

type FileMark = distinct uint32 ## a small number that stands for all that is in the files

func mix(mark: var FileMark; text: string) =
  for letter in text: mark = FileMark((uint32(mark) xor uint32(ord(letter))) * markFactor)

proc isInvented*(folder: string): bool = fileExists(folder / noteFile)

proc readNote*(folder: string): string =
  ## Which invented game a folder has, or "" if it has another game. No two are called the same,
  ## neither those from two numbers nor those of two versions of this program.
  if folder.isInvented: readFile(folder / noteFile) else: ""

proc writeInventedGame*(folder: string; seed: int) =
  ## Write the files into a folder.
  var maker = NameMaker(random: Random(state: uint32(seed)))
  var mark: FileMark
  createDir(folder)
  template write(name, contents: string) =
    let text = contents
    mark.mix(name & text)
    writeFile(folder / name, text)
  let teams = maker.makeTeams
  let players = maker.makePlayers(teams)
  write "TMDATA.DB1", teams.toDatabase(maker.random)
  write "PLAYERS.DB1", players.toDatabase(maker.random)
  write "MGDATA.DB1", maker.makeManagers(teams)
  write "EXNMES.TXT", maker.makeExtraNames(teams)
  write "PLHIST98.BIN", players.makeCareers(maker.random)
  write "HISCORES.BIN", maker.makeHall(teams)
  write "ENG_MTCH.TXT", makeComments()
  for number, (rise, capital) in letterSizes:
    write "MY" & $(number + 1) & ".FNT", makeFont(rise, capital)
  template drawLight(): int = maker.random.between(30, 130)
  for name in ["SILOGO", "EIDOS"]: write name & ".PCX", makePhoto(20, 30, 90)
  for number in photos:
    write "GEN_" & $number & ".PCX", makePhoto(drawLight(), drawLight(), drawLight())
  let summerPhoto = makePhoto(drawLight(), drawLight(), drawLight())
  for number in 1 .. summerPhotos: write "INT_" & $number & ".PCX", summerPhoto
  write "PITCH.GFX", makePitch()
  write noteFile, "The clubs and people of this game are made up, from the number " & $seed &
    ". The mark of these files is " & uint32(mark).toHex & "."
