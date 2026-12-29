## The recordings of Championship Manager 2, for 95/96 or 96/97: spoken comments on a match, the
## names of teams, and what the crowd and the referee do. Version 97/98 came without them, but its
## comments still have the same numbers. The folder of the player's copy is only ever read.
##
## `SND.LIS` says which recordings a comment has, each with a digit before it:
##
##     0102 26 2 601.RAW 0 606.RAW 1 613.RAW
##
## `assets/spoken_names.txt` says the same for the names of teams, and `assets/extra_comments.txt`
## for what was recorded, but never used.

import std/[options, os, sequtils, strutils, tables]
import bytes, game_files

# --- Packed voices ---
# A voice in a quarter of its size, as "IMA ADPCM" does it: four bits for each number say how far it
# is from the one before, and the steps get longer or shorter with what there is to say. A little
# noise is added that way, 22 dB below the voice.

const
  stepLengths = [
    7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66,
    73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408,
    449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066,
    2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630,
    9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794,
    32767]
  stepChanges = [-1, -1, -1, -1, 2, 4, 6, 8] ## of the place in the list, by how far it went
  (farthest, downwards) = (7, 8) ## the first three bits, and the last one

type Voice = object
  ## How far the packing or unpacking has come.
  value, step: int

func follow(voice: var Voice; code: int) =
  ## Go on by one number.
  let length = stepLengths[voice.step]
  let distance = (2 * (code and farthest) + 1) * length div 8
  let value = if code >= downwards: voice.value - distance else: voice.value + distance
  voice.value = value.clamp(int(int16.low), int(int16.high))
  voice.step = (voice.step + stepChanges[code and farthest]).clamp(0, stepLengths.high)

func packNumber(voice: var Voice; number: int): int =
  let distance = number - voice.value
  result = min(farthest, 4 * abs(distance) div stepLengths[voice.step])
  if distance < 0: result += downwards
  voice.follow(result)

func packVoice*(recording: string): string =
  ## Two numbers in each byte. If there is an odd one, or half a number, it is left out.
  const pair = 2 * sizeof(int16)
  result = newString(recording.len div pair)
  var voice = Voice()
  for i, codes in result.mpairs:
    let first = voice.packNumber(recording.read(i * pair, int16))
    codes = char(first + 16 * voice.packNumber(recording.read(i * pair + sizeof(int16), int16)))

func unpackVoice*(packed: string): string =
  result = newString(2 * sizeof(int16) * packed.len)
  var (voice, at) = (Voice(), 0)
  for codes in packed:
    for code in [ord(codes) mod 16, ord(codes) div 16]:
      voice.follow(code)
      result.write(at, int16(voice.value))
      at += sizeof(int16)

# --- Recordings ---

type
  Noise* = enum
    ## 8 bits without a sign, 11,025 times a second.
    crowdNoise = "crowd.pcm", longWhistle = "reflong.pcm", shortWhistle = "refsht.pcm",
    cheerNoise = "crcheer.pcm", booNoise = "crboo.pcm", gaspNoise = "crgasp.pcm"
  NamePlace* = enum
    ## Where the name of the team belongs that a comment is about. The digits of `SND.LIS`.
    noName, nameFirst, nameLast
  Speech = object
    ## Something that is said about a match. It has 16 bits with a sign, 22,050 times a second.
    namePlace*: NamePlace
    file: string ## without its folder, in small letters
  Extra = object
    ## What the older versions never say, though it was recorded.
    trail: seq[seq[int]] ## the comments that it needs, one after the other; of several any will do
    speeches: seq[Speech]
  Recordings* = ref object
    noises: array[Noise, string]
    speeches: Table[int, seq[Speech]] ## by the number of the comment
    comments, teams: GameFiles

const
  listFile = "snd.lis"
  (commentFolder, teamFolder, noiseFolder) = ("comment", "teams", "sounds")
  (ending, packedEnding) = (".raw", ".adpcm")
  silence = "silent.raw"
  mostDigits = 4 ## of the number of a comment
  otherMeaning = 410 ## Then the goalkeeper tipped the ball behind, and now he loses it.
  quietSpell* = -1 ## stands for a comment when nothing has happened for a while
  nameList = staticRead("../../assets/spoken_names.txt")
  extraList = staticRead("../../assets/extra_comments.txt")

func readNames(list: string): Table[string, seq[string]] =
  ## The files with the name of each team.
  result = initTable[string, seq[string]]()
  for line in list.splitLines:
    if line == "" or line.startsWith('#'): continue
    let parts = line.split(": ", maxsplit = 1)
    for name in parts[1].split(" | "): result[name] = parts[0].splitWhitespace

const teamNames = nameList.readNames

func readSpeeches(words: openArray[string]): seq[Speech] =
  ## Recordings, each with a digit before it.
  result = @[]
  for i in countup(0, words.high - 1, 2):
    let file = words[i + 1].toLowerAscii
    if words[i] in ["0", "1", "2"] and file != silence:
      result.add Speech(namePlace: NamePlace(words[i].parseInt), file: file)

func readExtras(list: string): seq[Extra] =
  result = @[]
  for line in list.splitLines:
    if line == "" or line.startsWith('#'): continue
    let parts = line.split(": ", maxsplit = 1)
    var extra = Extra(speeches: parts[1].splitWhitespace.readSpeeches)
    for speech in extra.speeches.mitems: speech.file.add ending
    for step in parts[0].splitWhitespace:
      extra.trail.add step.split('/').mapIt(if it == "quiet": quietSpell else: it.parseInt)
    result.add extra

const extras = extraList.readExtras

func readSpeeches(list: string): Table[int, seq[Speech]] =
  ## Which recordings each comment has. A line that is not as it should be is left out.
  result = initTable[int, seq[Speech]]()
  for line in list.splitLines:
    let words = line.splitWhitespace
    if words.len < 4 or words[0].len > mostDigits or not words[0].allCharsInSet(Digits): continue
    let speeches = words[2 .. ^1].readSpeeches
    if speeches.len > 0: result[words[0].parseInt] = speeches
  result.del otherMeaning

proc findInner(folder, name: string): string =
  ## A folder within another, whatever letters its name has, or "".
  result = ""
  for kind, path in walkDir(folder):
    if kind in {pcDir, pcLinkToDir} and path.extractFilename.toLowerAscii == name: return path

proc openInner(folder, name: string): GameFiles =
  let inner = folder.findInner(name)
  if inner == "": GameFiles() else: openGameFiles(inner)

proc openRecordings*(folder: string): Recordings =
  ## What there is in a folder.
  result = Recordings(comments: folder.openInner(commentFolder),
                      teams: folder.openInner(teamFolder))
  result.speeches = openGameFiles(folder).readIfPossible(listFile).readSpeeches
  let noises = folder.openInner(noiseFolder)
  for noise in Noise: result.noises[noise] = noises.readIfPossible($noise)

func toPacked(file: string): string = file.changeFileExt(packedEnding)
  ## What a recording is called in the program's own folder.

func hasVoice(files: GameFiles; file: string): bool =
  files.findPath(file).isSome or files.findPath(file.toPacked).isSome

func hasNoises*(recordings: Recordings): bool = recordings.noises.anyIt(it != "")

func hasSpeeches*(recordings: Recordings): bool =
  ## Are there any comments? One without its file counts too, as nobody wants to look for all.
  recordings.speeches.len > 0 and
    toSeq(recordings.speeches.values).anyIt(recordings.comments.hasVoice(it[0].file))

func hasExtras*(recordings: Recordings): bool =
  ## Is there anything that the older versions never say?
  recordings.hasSpeeches and
    extras.anyIt(it.speeches.anyIt(recordings.comments.hasVoice(it.file)))

func noise*(recordings: Recordings; noise: Noise): string = recordings.noises[noise]
  ## The recording, or "" if there is none.

proc readVoice(files: GameFiles; file: string): string =
  ## A part of what is said. If a file is damaged, half a number at its end is left out: nothing
  ## could be heard with it.
  let packed = file.toPacked
  if files.findPath(packed).isSome: return files.readIfPossible(packed).unpackVoice
  result = files.readIfPossible(file)
  result.setLen(result.len - result.len mod sizeof(int16))

func filesOfTeam*(recordings: Recordings; names: openArray[string]): seq[string] =
  ## Those with the name of a team, of which any will do. It is known by one of these names.
  for name in names:
    let files = teamNames.getOrDefault(name).mapIt(it & ending)
      .filterIt(recordings.teams.hasVoice(it))
    if files.len > 0: return files
  @[]

func fits(extra: Extra; trail: openArray[int]): bool =
  ## Were the last comments those that it needs?
  let start = trail.len - extra.trail.len
  if start < 0: return false
  for i, numbers in extra.trail:
    if trail[start + i] notin numbers: return false
  true

func speechesOn*(recordings: Recordings; trail: openArray[int]; hasName: bool;
                 withExtras = false): seq[Speech] =
  ## What can be said for the last one of some comments. Without a recording of the name, only what
  ## does not need one.
  result = recordings.speeches.getOrDefault(trail[^1])
  if withExtras:
    for extra in extras:
      if extra.fits(trail): result.add extra.speeches
  result.keepItIf((hasName or it.namePlace == noName) and recordings.comments.hasVoice(it.file))

proc read*(recordings: Recordings; speech: Speech; team: string): string =
  ## All of what is said, with the name of the team from its file.
  let comment = recordings.comments.readVoice(speech.file)
  case speech.namePlace
  of noName: comment
  of nameFirst: recordings.teams.readVoice(team) & comment
  of nameLast: comment & recordings.teams.readVoice(team)

# --- Copies ---
# The recordings in the program's own folder.

proc packVoices(source, target: string) =
  if source == "": return
  createDir(target)
  let files = openGameFiles(source)
  for file in files.findNames("", ending):
    writeFile(target / file.toPacked, files.readIfPossible(file).packVoice)

proc copyRecordings*(source, target: string) =
  ## Copy all that can be heard in a match, the voices in a quarter of their size.
  let list = openGameFiles(source).readIfPossible(listFile)
  if list != "": writeFile(target / listFile, list)
  for name in [commentFolder, teamFolder]: packVoices(source.findInner(name), target / name)
  let noises = source.findInner(noiseFolder)
  if noises != "": copyDir(noises, target / noiseFolder)
