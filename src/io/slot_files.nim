## The parts that the files of a saved game are made of: numbers, texts and lists of records.
##
## Each routine moves one part between a file and a value, in the direction the file was opened for.

import bytes, records, texts

type
  SlotStream* = object
    ## A file that is read or written from its beginning to its end.
    data*: string
    at: int ## how much of it is read
    isReading*: bool
  SlotRecord* = object
    ## One record of a list as it is in the file.
    texts: seq[string] ## in the game's own letters
    fields: string
  Words* = object
    ## The texts of a record, for reading or for writing. Those that nobody asks for stay.
    texts: seq[string]
    isReading: bool
  SlotFileError* = object of CatchableError

func openForReading*(data: string): SlotStream = SlotStream(data: data, isReading: true)

func openForWriting*(): SlotStream = SlotStream()

func finish*(file: SlotStream) =
  ## Make sure that the whole file was read.
  if file.at < file.data.len: raise newException(SlotFileError, "there is more in the file")

func text*(words: var Words; number: int; value: var string) =
  ## One of the texts.
  if words.isReading: value = words.texts[number].decode
  else: words.texts[number] = value.encode

func part*(file: var SlotStream; size: int; bytes: var string) =
  ## So many bytes, whatever they mean. Those that are missing when writing are 0.
  if file.isReading:
    if file.at + size > file.data.len:
      raise newException(SlotFileError, "the file is too short")
    bytes = file.data[file.at ..< file.at + size]
    file.at += size
  else:
    bytes.setLen(size)
    file.data.add bytes

func number*(file: var SlotStream; T: typedesc[SomeInteger]; value: var int) =
  ## A whole number that is stored as a `T`.
  var bytes = newString(sizeof(T))
  if not file.isReading: bytes.write(0, T(value))
  file.part(sizeof(T), bytes)
  if file.isReading: value = int(bytes.read(0, T))

func text(file: var SlotStream; bytes: var string) =
  ## A text after its length.
  var length = bytes.len
  file.number(int16, length)
  file.part(length, bytes)

func item[T](file: var SlotStream; size: int; item: var T; record: var SlotRecord) =
  ## One record, with its texts in front.
  mixin exchange
  var words = Words(texts: record.texts, isReading: file.isReading)
  if not file.isReading:
    record.fields.setLen(size)
    record.fields.writeFields(item)
    words.exchange(item)
  for text in words.texts.mitems: file.text(text)
  file.part(size, record.fields)
  if file.isReading:
    record.fields.readFields(item)
    words.exchange(item)
  record.texts = words.texts

func items*[T](file: var SlotStream; texts, size: int; items: var seq[T];
               records: var seq[SlotRecord]) =
  ## As many records as there are items, each with so many texts and a `size` in bytes.
  records.setLen(items.len)
  for i, item in items.mpairs:
    records[i].texts.setLen(texts)
    file.item(size, item, records[i])

func list*[T](file: var SlotStream; Count: typedesc; texts, size: int; items: var seq[T];
              records: var seq[SlotRecord]) =
  ## The same after their number.
  var count = items.len
  file.number(Count, count)
  items.setLen(count)
  file.items(texts, size, items, records)
