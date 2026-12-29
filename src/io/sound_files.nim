## The recordings of Championship Manager 2, for 95/96 or 96/97: spoken comments on a match, the
## names of teams, and what the crowd and the referee do. Version 97/98 came without them, but its
## comments still have the same numbers. The folder of the player's copy is only ever read.
##
## `SND.LIS` says which recordings a comment has, each with a digit before it:
##
##     0102 26 2 601.RAW 0 606.RAW 1 613.RAW
##
## `assets/spoken_names.txt` says the same for the names of teams.

import std/[options, os, sequtils, strutils, tables]
import game_files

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
  Recordings* = ref object
    noises: array[Noise, string]
    speeches: Table[int, seq[Speech]] ## by the number of the comment
    comments, teams: GameFiles

const
  soundList* = "snd.lis"
  (commentFolder, teamFolder, noiseFolder) = ("comment", "teams", "sounds")
  soundFolders* = [commentFolder, teamFolder, noiseFolder]
  ending = ".raw"
  silence = "silent.raw"
  mostDigits = 4 ## of the number of a comment
  otherMeaning = 410 ## Then the goalkeeper tipped the ball behind, and now he loses it.
  nameList = staticRead("../../assets/spoken_names.txt")

func readNames(list: string): Table[string, seq[string]] =
  ## The files with the name of each team.
  result = initTable[string, seq[string]]()
  for line in list.splitLines:
    if line == "" or line.startsWith('#'): continue
    let parts = line.split(": ", maxsplit = 1)
    for name in parts[1].split(" | "): result[name] = parts[0].splitWhitespace

const teamNames = nameList.readNames

func readSpeeches(list: string): Table[int, seq[Speech]] =
  ## Which recordings each comment has. A line that is not as it should be is left out.
  result = initTable[int, seq[Speech]]()
  for line in list.splitLines:
    let words = line.splitWhitespace
    if words.len < 4 or words[0].len > mostDigits or not words[0].allCharsInSet(Digits): continue
    var speeches: seq[Speech] = @[]
    for i in countup(2, words.high - 1, 2):
      let file = words[i + 1].toLowerAscii
      if words[i] in ["0", "1", "2"] and file != silence:
        speeches.add Speech(namePlace: NamePlace(words[i].parseInt), file: file)
    if speeches.len > 0: result[words[0].parseInt] = speeches
  result.del otherMeaning

proc findInner*(folder, name: string): string =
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
  result.speeches = openGameFiles(folder).readIfPossible(soundList).readSpeeches
  let noises = folder.openInner(noiseFolder)
  for noise in Noise: result.noises[noise] = noises.readIfPossible($noise)

func hasNoises*(recordings: Recordings): bool = recordings.noises.anyIt(it != "")

func hasSpeeches*(recordings: Recordings): bool =
  ## Are there any comments? One without its file counts too, as nobody wants to look for all.
  recordings.speeches.len > 0 and
    toSeq(recordings.speeches.values).anyIt(recordings.comments.findPath(it[0].file).isSome)

func noise*(recordings: Recordings; noise: Noise): string = recordings.noises[noise]
  ## The recording, or "" if there is none.

proc readVoice(files: GameFiles; file: string): string =
  ## A part of what is said. If a file is damaged, half a number at its end is left out: nothing
  ## could be heard with it.
  result = files.readIfPossible(file)
  result.setLen(result.len - result.len mod sizeof(int16))

func filesOfTeam*(recordings: Recordings; names: openArray[string]): seq[string] =
  ## Those with the name of a team, of which any will do. It is known by one of these names.
  for name in names:
    let files = teamNames.getOrDefault(name).mapIt(it & ending)
      .filterIt(recordings.teams.findPath(it).isSome)
    if files.len > 0: return files
  @[]

func speechesOn*(recordings: Recordings; number: int; hasName: bool): seq[Speech] =
  ## What can be said for a comment. Without a recording of the name, only what does not need one.
  recordings.speeches.getOrDefault(number)
    .filterIt((hasName or it.namePlace == noName) and recordings.comments.findPath(it.file).isSome)

proc read*(recordings: Recordings; speech: Speech; team: string): string =
  ## All of what is said, with the name of the team from its file.
  let comment = recordings.comments.readVoice(speech.file)
  case speech.namePlace
  of noName: comment
  of nameFirst: recordings.teams.readVoice(team) & comment
  of nameLast: comment & recordings.teams.readVoice(team)
