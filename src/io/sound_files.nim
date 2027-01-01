## The recordings of Championship Manager 2, for 95/96 or 96/97: spoken comments on a match, the
## names of teams, and what the crowd and the referee do. Version 97/98 came without them, but its
## comments still have the same numbers, and a few new ones. The folder of the player's copy is only
## ever read.
##
## `SND.LIS` says which recordings a comment has, each with a digit before it:
##
##     0102 26 2 601.RAW 0 606.RAW 1 613.RAW
##
## `assets/spoken_names.txt` says the same for the names of teams, and `assets/extra_comments.txt`
## for what was recorded, but never used. The versions for France and Italy say in their databases
## which recordings have the names.

import std/[options, os, sequtils, sets, strutils, tables, typedthreads]
import databases, game_files, official_texts, ogg_files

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
    names: Table[string, seq[string]] ## the files for each team, if they are not the usual ones
    language*: CommentLanguage ## that is spoken

const
  listFile = "snd.lis"
  nameFile = "names.txt" ## a list of names like the program's own, for recordings with others
  languageFile = "language.txt" ## says which one is spoken, if it is not English
  (commentFolder, teamFolder, noiseFolder) = ("comment", "teams", "sounds")
  (ending, packedEnding) = (".raw", ".ogg")
  speechRate* = 22050 ## of the numbers of a voice in a second
  silence = "silent.raw"
  mostDigits = 4 ## of the number of a comment
  otherMeaning = 410 ## Then the goalkeeper tipped the ball behind, and now he loses it.
  olderNumbers* = {606: 600, 607: 600, 455: 405, 457: 405, 456: 407, 458: 407}.toTable
    ## What 95/96 and 96/97 said instead of a comment that only 97/98 has: that it is a goal, that
    ## somebody clears the ball, or that the goalkeeper smothers it.
  quietSpell* = -1 ## stands for a comment when nothing has happened for a while
  nameList = staticRead("../../assets/spoken_names.txt")
  extraList = staticRead("../../assets/extra_comments.txt")

func readNames(list: string): Table[string, seq[string]] =
  ## The files with the name of each team.
  result = initTable[string, seq[string]]()
  for line in list.splitLines:
    if line == "" or line.startsWith('#'): continue
    let parts = line.split(": ", maxsplit = 1)
    if parts.len < 2: continue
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
  for (path, isFolder) in folder.walkFolder:
    if isFolder and path.extractFilename.toLowerAscii == name: return path

proc openInner(folder, name: string): GameFiles =
  let inner = folder.findInner(name)
  if inner == "": GameFiles() else: openGameFiles(inner)

proc openRecordings*(folder: string): Recordings =
  ## What there is in a folder.
  result = Recordings(comments: folder.openInner(commentFolder),
                      teams: folder.openInner(teamFolder))
  let files = openGameFiles(folder)
  result.speeches = files.readIfPossible(listFile).readSpeeches
  result.names = files.readIfPossible(nameFile).readNames
  for language in CommentLanguage:
    if files.readIfPossible(languageFile) == $language: result.language = language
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

func countVoices(names: Table[string, seq[string]]; teams: GameFiles): int =
  ## How many of the files in a list are there.
  toSeq(names.values).concat.deduplicate.countIt(teams.hasVoice(it & ending))

func areUsual(recordings: Recordings): bool = recordings.names.len == 0
  ## Are they in English? It is not known what the others never say.

func hasExtras*(recordings: Recordings): bool =
  ## Is there anything that the older versions never say?
  recordings.hasSpeeches and recordings.areUsual and
    extras.anyIt(it.speeches.anyIt(recordings.comments.hasVoice(it.file)))

func noise*(recordings: Recordings; noise: Noise): string = recordings.noises[noise]
  ## The recording, or "" if there is none.

proc readVoice(files: GameFiles; file: string): string =
  ## A part of what is said. If a file is damaged, half a number at its end is left out: nothing
  ## could be heard with it.
  let packed = file.toPacked
  if files.findPath(packed).isSome: return files.readIfPossible(packed).fromOgg
  result = files.readIfPossible(file)
  result.setLen(result.len - result.len mod sizeof(int16))

func filesOfTeam*(recordings: Recordings; names: openArray[string]): seq[string] =
  ## Those with the name of a team, of which any will do. It is known by one of these names.
  let known = if recordings.areUsual: teamNames else: recordings.names
  for name in names:
    let files = known.getOrDefault(name).mapIt(it & ending)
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
  let number = trail[^1]
  result = recordings.speeches.getOrDefault(number)
  if result.len == 0 and number in olderNumbers:
    result = recordings.speeches.getOrDefault(olderNumbers[number])
  if withExtras and recordings.areUsual:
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
# The recordings in the program's own folder. Several threads pack the voices: there are thousands.

const
  packers = 4
  voicesAtOnce = 16 ## for each of them: about three megabytes

type
  Packing = object
    ## The work of one thread.
    voices: seq[tuple[target, recording: string]]
    isDone: bool
  Packings = array[packers, Packing]

proc pack(packing: ptr Packing) {.thread.} =
  try:
    for voice in packing.voices: writeFile(voice.target, voice.recording.toOgg(speechRate))
    packing.isDone = true
  except CatchableError: discard # whoever waits for it sees that

proc listNames(source: string): string =
  ## The lines of `nameFile` by the database beside the recordings, or "" if the program's own list
  ## knows as many of them.
  const (field, silent) = ("wav", "silent")
  result = ""
  let teams = try: openGameFiles(source).readIfPossible(teamFile).readAnyDatabase
              except DatabaseError: return
  if not teams.has(field): return
  for row in 0 ..< teams.len:
    let file = teams.text(row, field).toLowerAscii
    let names = ["UK Long Name", "UK Short Name"].mapIt(teams.text(row, it).inEnglish)
      .filterIt(it != "").deduplicate
    if file notin ["", silent]: result.add file & ": " & names.join(" | ") & "\n"
  let voices = source.openInner(teamFolder)
  if result.readNames.countVoices(voices) <= teamNames.countVoices(voices): result = ""

type Voice = tuple[path, target: string] ## where a recording is, and where it goes

proc listVoices(source, target: string): seq[Voice] =
  result = @[]
  for name in [commentFolder, teamFolder]:
    let files = source.openInner(name)
    for file in files.findNames("", ending):
      result.add (files.findPath(file).get, target / name / file.toPacked)

proc readVoices(voices: openArray[Voice]): Packings =
  ## What each thread has to do for these. The threads do not read them themselves, as each would
  ## have to open an archive anew. One that cannot be read is empty.
  result = default(Packings)
  for i, voice in voices:
    result[i mod packers].voices.add (voice.target, voice.path.readIfPossible)

proc packVoices(voices: seq[Voice]; tell: TellProgress) =
  ## Raises an `IOError` if that is not possible.
  const atOnce = packers * voicesAtOnce
  for folder in voices.mapIt(it.target.parentDir).deduplicate: createDir(folder)
  var packings = default(Packings)
  for start in countup(0, voices.len + atOnce - 1, atOnce):
    # While the threads do one part, the next one is read. At first they have nothing to do.
    var threads: array[packers, Thread[ptr Packing]]
    for i, packing in packings.mpairs: createThread(threads[i], pack, addr packing)
    let next = readVoices(voices[min(start, voices.len) ..< min(start + atOnce, voices.len)])
    joinThreads(threads)
    if not packings.allIt(it.isDone): raise newException(IOError, "not all voices were packed")
    if tell != nil: tell(min(start, voices.len) / max(voices.len, 1))
    packings = next

proc copyRecordings*(source, target: string; tell: TellProgress = nil) =
  ## Copy all that can be heard in a match, the voices in an eighth of their size. They are in the
  ## language of the comments beside them.
  let files = openGameFiles(source)
  let (list, names) = (files.readIfPossible(listFile), source.listNames)
  let commentary = files.findCommentary
  let language = if commentary.isNone: english else: commentary.get.readIfPossible.guessLanguage
  if list != "": writeFile(target / listFile, list)
  if names != "": writeFile(target / nameFile, names)
  if language != english: writeFile(target / languageFile, $language)
  packVoices(listVoices(source, target), tell)
  let noises = source.findInner(noiseFolder)
  if noises == "": return
  createDir(target / noiseFolder)
  for (path, isFolder) in noises.walkFolder:
    if not isFolder: path.copyAny(target / noiseFolder / path.extractFilename)

proc listRecordings*(folder: string): seq[string] =
  ## Where all files of a folder are that a match needs to be heard.
  result = @[]
  let files = openGameFiles(folder)
  for name in [listFile, nameFile, languageFile]:
    let list = files.findPath(name)
    if list.isSome: result.add list.get
  for name in [commentFolder, teamFolder, noiseFolder]:
    let inner = folder.findInner(name)
    if inner != "": result.add toSeq(walkDirRec(inner))

proc readTelling*(folder: string): string =
  ## What tells these recordings from others, also in a copy, where the voices are packed. Only the
  ## version for France has the first one of these files, and only that for Italy the other one.
  const tellingTeams = ["fr01.raw", "eng100.raw"]
  let recordings = folder.openRecordings
  openGameFiles(folder).readIfPossible(listFile) & recordings.noises.join &
    tellingTeams.filterIt(recordings.teams.hasVoice(it)).join

proc isCopied*(source, copy: string): bool =
  ## Is all that can be heard in a folder in this copy of one? Voices are told by their names, as
  ## packing changes them a little. Without them their list says nothing.
  proc readList(folder: string): string = openGameFiles(folder).readIfPossible(listFile)
  if source.openRecordings.hasSpeeches and source.readList != copy.readList: return false
  for name in [commentFolder, teamFolder]:
    let packed = copy.openInner(name).findNames("", packedEnding).toHashSet
    for file in source.openInner(name).findNames("", ending):
      if file.toPacked notin packed: return false
  let (noises, copied) = (source.openInner(noiseFolder), copy.openInner(noiseFolder))
  toSeq(Noise).allIt(noises.readIfPossible($it) == copied.readIfPossible($it))
