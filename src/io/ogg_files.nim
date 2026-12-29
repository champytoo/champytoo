## Voices as files of the kind Ogg Vorbis. The library of its makers becomes a part of the program.
##
## A voice is one channel of numbers with 16 bits. Its length stays exactly the same.

import std/[macros, os, sequtils, strutils]

# --- Library ---

const
  # With `/` in all paths, also when a computer with another system compiles the game for Windows.
  thisFile = currentSourcePath().replace('\\', '/')
  thisFolder = thisFile[0 ..< thisFile.rfind('/')]
  packages = thisFolder & "/../../work/packages" # which `tools/setup.sh` fetches
  included = [thisFolder, packages & "/ogg/include", packages & "/vorbis/include",
              packages & "/vorbis/lib"]
    ## This folder has `ogg/config_types.h`, which the library needs on Linux.

macro compileAll(folder: static string; names: static string) =
  ## Make files of C a part of the program.
  result = newStmtList()
  for name in names.splitWhitespace:
    result.add nnkPragma.newTree(newColonExpr(ident"compile", newLit(folder & "/" & name & ".c")))

{.passC: included.mapIt("-I" & it.quoteShell).join(" ").}
compileAll(packages & "/ogg/src", "bitwise framing")
compileAll(packages & "/vorbis/lib", """analysis bitrate block codebook envelope floor0 floor1 info
  lookup lpc lsp mapping0 mdct psy registry res0 sharedbook smallft synthesis vorbisenc vorbisfile
  window""")

type
  Page {.importc: "ogg_page", header: "<ogg/ogg.h>".} = object
    header, body: cstring
    headerSize {.importc: "header_len".}, bodySize {.importc: "body_len".}: clong
  Packet {.importc: "ogg_packet", header: "<ogg/ogg.h>".} = object
  Stream {.importc: "ogg_stream_state", header: "<ogg/ogg.h>".} = object
  Info {.importc: "vorbis_info", header: "<vorbis/codec.h>".} = object
  Remarks {.importc: "vorbis_comment", header: "<vorbis/codec.h>".} = object
  Analysis {.importc: "vorbis_dsp_state", header: "<vorbis/codec.h>".} = object
  Block {.importc: "vorbis_block", header: "<vorbis/codec.h>".} = object
  Channels = ptr UncheckedArray[ptr UncheckedArray[cfloat]]
  VoiceFile {.importc: "OggVorbis_File", header: "<vorbis/vorbisfile.h>".} = object
  Reader {.importc: "ov_callbacks", header: "<vorbis/vorbisfile.h>".} = object
    read {.importc: "read_func".}: proc (target: pointer; size, count: csize_t;
                                         source: pointer): csize_t {.cdecl.}
    seek {.importc: "seek_func".}, close {.importc: "close_func".}: pointer
    tell {.importc: "tell_func".}: pointer
      ## Without these a file can only be read from its beginning to its end.

{.push importc: "ogg_stream_$1", header: "<ogg/ogg.h>".}
proc init(stream: ptr Stream; number: cint): cint
proc clear(stream: ptr Stream): cint {.discardable.}
proc packetin(stream: ptr Stream; packet: ptr Packet): cint
proc flush(stream: ptr Stream; page: ptr Page): cint
proc pageout(stream: ptr Stream; page: ptr Page): cint
{.pop.}
{.push header: "<vorbis/codec.h>".}
proc init(info: ptr Info) {.importc: "vorbis_info_init".}
proc clear(info: ptr Info) {.importc: "vorbis_info_clear".}
proc init(remarks: ptr Remarks) {.importc: "vorbis_comment_init".}
proc clear(remarks: ptr Remarks) {.importc: "vorbis_comment_clear".}
proc init(analysis: ptr Analysis; info: ptr Info): cint {.importc: "vorbis_analysis_init".}
proc clear(analysis: ptr Analysis) {.importc: "vorbis_dsp_clear".}
proc init(analysis: ptr Analysis; part: ptr Block): cint {.importc: "vorbis_block_init".}
proc clear(part: ptr Block): cint {.importc: "vorbis_block_clear", discardable.}
proc takeHeaders(analysis: ptr Analysis; remarks: ptr Remarks;
                 first, second, third: ptr Packet): cint
  {.importc: "vorbis_analysis_headerout".}
proc makeRoom(analysis: ptr Analysis; count: cint): Channels {.importc: "vorbis_analysis_buffer".}
proc wrote(analysis: ptr Analysis; count: cint): cint {.importc: "vorbis_analysis_wrote".}
proc takeBlock(analysis: ptr Analysis; part: ptr Block): cint
  {.importc: "vorbis_analysis_blockout".}
proc analyze(part: ptr Block; packet: ptr Packet): cint {.importc: "vorbis_analysis".}
proc add(part: ptr Block): cint {.importc: "vorbis_bitrate_addblock".}
proc takePacket(analysis: ptr Analysis; packet: ptr Packet): cint
  {.importc: "vorbis_bitrate_flushpacket".}
{.pop.}
proc choose(info: ptr Info; channels, rate: clong; quality: cfloat): cint
  {.importc: "vorbis_encode_init_vbr", header: "<vorbis/vorbisenc.h>".}
{.push header: "<vorbis/vorbisfile.h>".}
proc open(source: pointer; file: ptr VoiceFile; begun: cstring; size: clong; reader: Reader): cint
  {.importc: "ov_open_callbacks".}
proc read(file: ptr VoiceFile; target: pointer; size, isBigEndian, width, isSigned: cint;
          section: ptr cint): clong {.importc: "ov_read".}
proc clear(file: ptr VoiceFile): cint {.importc: "ov_clear", discardable.}
{.pop.}

# --- Writing ---

type Writer = object
  ## What the library needs to know from the beginning to the end of a file.
  info: Info
  remarks: Remarks
  analysis: Analysis
  part: Block
  stream: Stream
  file: string

const
  quality = -0.1 ## The lowest one, up to 1. With these recordings nobody hears a difference.
  mostAtOnce = 4096 ## numbers
  highest = 32768 ## A loudness of 1 is so much in a file with 16 bits.
  numberSize = sizeof(int16)

proc ensure(result: cint) =
  if result < 0: raise newException(ValueError, "Vorbis cannot do that: " & $result)

proc add(file: var string; text: cstring; size: int) =
  let start = file.len
  file.setLen(start + size)
  if size > 0: copyMem(addr file[start], text, size)

proc addPages(writer: var Writer; isBeginning = false) =
  ## Write the pages that are full. What stands at the beginning of a file has pages of its own.
  var page = Page()
  while (if isBeginning: flush(addr writer.stream, addr page)
         else: pageout(addr writer.stream, addr page)) != 0:
    writer.file.add(page.header, page.headerSize)
    writer.file.add(page.body, page.bodySize)

proc begin(writer: var Writer; rate: int) =
  init(addr writer.info)
  ensure choose(addr writer.info, channels = 1, clong(rate), quality)
  ensure init(addr writer.analysis, addr writer.info)
  ensure init(addr writer.analysis, addr writer.part)
  ensure init(addr writer.stream, number = 1)
  init(addr writer.remarks)
  var headers: array[3, Packet]
  ensure takeHeaders(addr writer.analysis, addr writer.remarks, addr headers[0], addr headers[1],
                     addr headers[2])
  for header in headers.mitems: ensure packetin(addr writer.stream, addr header)
  writer.addPages(isBeginning = true)

proc put(writer: var Writer; voice: openArray[int16]) =
  ## The next numbers, or none at the end.
  if voice.len > 0:
    let room = makeRoom(addr writer.analysis, cint(voice.len))
    for i, number in voice: room[0][i] = cfloat(number) / highest
  ensure wrote(addr writer.analysis, cint(voice.len))
  while takeBlock(addr writer.analysis, addr writer.part) == 1:
    ensure analyze(addr writer.part, nil)
    ensure add(addr writer.part)
    var packet = Packet()
    while takePacket(addr writer.analysis, addr packet) == 1:
      ensure packetin(addr writer.stream, addr packet)
      writer.addPages

proc close(writer: var Writer) =
  clear(addr writer.stream)
  clear(addr writer.part)
  clear(addr writer.analysis)
  clear(addr writer.remarks)
  clear(addr writer.info)

proc toOgg*(voice: string; rate: int): string =
  ## The file of a voice, which has so many numbers a second. Half a number at its end is left out.
  var writer = Writer()
  var numbers = newSeq[int16](voice.len div numberSize)
  if numbers.len > 0: copyMem(addr numbers[0], addr voice[0], numbers.len * numberSize)
  try:
    writer.begin(rate)
    for start in countup(0, numbers.high, mostAtOnce):
      writer.put(numbers.toOpenArray(start, min(start + mostAtOnce, numbers.len) - 1))
    writer.put([])
    result = writer.file
  finally: writer.close

# --- Reading ---

type Source = object
  file: string
  at: int

proc readOn(target: pointer; size, count: csize_t; source: pointer): csize_t {.cdecl.} =
  ## Give the library the next bytes of a file.
  let source = cast[ptr Source](source)
  let taken = min(int(size * count), source.file.len - source.at)
  if taken > 0: copyMem(target, addr source.file[source.at], taken)
  source.at += taken
  csize_t(taken)

proc fromOgg*(file: string): string =
  ## The voice in a file, or as much of it as is whole.
  result = ""
  var (source, voice) = (Source(file: file), VoiceFile())
  let reader = Reader(read: readOn, seek: nil, close: nil, tell: nil)
  if open(addr source, addr voice, begun = nil, size = 0, reader) < 0: return
  var part = newString(mostAtOnce)
  var section = cint(0)
  while true:
    let size = read(addr voice, addr part[0], cint(part.len), isBigEndian = 0, cint(numberSize),
                    isSigned = 1, addr section)
    if size <= 0: break
    result.add part[0 ..< size]
  clear(addr voice)
