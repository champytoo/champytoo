## The graphics card: a picture of 640x480 in 256 colors, which the program sees through a window
## of 64 KB, one bank at a time.

import std/locks
import guest_memory, layout

const
  pictureWidth* = 640
  pictureHeight* = 480
  bankSize = 0x10000
  bankCount = 8
  levels = 64 ## of each part of a color

type
  Color* = object
    red*, green*, blue*: uint8
  Palette* = array[256, Color]
  Picture* = array[pictureWidth * pictureHeight, uint8] ## the palette index of each pixel
  CardContents* = object
    ## All that the card remembers.
    banks: array[bankCount * bankSize, uint8] ## the shown bank is older here than in the window
    palette: array[256 * 3, uint8] ## levels of red, green and blue
    shownBank, paletteAt, status: int32
  GraphicsCard* = object
    contents*: CardContents
    turn: Lock ## held while a picture is copied, or a bank is changed

proc init*(card: var GraphicsCard) =
  ## Prepare the card to be used by more than one thread.
  initLock(card.turn)

proc showBank*(card: var GraphicsCard; memory: GuestMemory; bank: int) =
  ## Show another part of the picture in the window.
  let window = memory.place(videoWindow, bankSize)
  template bankAt(number: int32): untyped = card.contents.banks[number.int * bankSize]
  withLock card.turn:
    copyMem(addr bankAt(card.contents.shownBank), window, bankSize)
    card.contents.shownBank = int32(bank and (bankCount - 1))
    copyMem(window, addr bankAt(card.contents.shownBank), bankSize)

proc copyPicture*(card: var GraphicsCard; memory: GuestMemory; picture: var Picture) =
  ## Copy what is on the screen now, without disturbing the program.
  withLock card.turn:
    copyMem(addr picture, addr card.contents.banks, sizeof(picture))
    let start = card.contents.shownBank.int * bankSize
    if start < sizeof(picture):
      let size = min(bankSize, sizeof(picture) - start)
      copyMem(addr picture[start], memory.place(videoWindow, size), size)

func readPalette*(card: GraphicsCard): Palette =
  ## The colors, with 256 levels for the card's 64.
  func level(at: int): uint8 = uint8(card.contents.palette[at].int * 255 div (levels - 1))
  for i, color in result.mpairs:
    color = Color(red: level(3 * i), green: level(3 * i + 1), blue: level(3 * i + 2))

func choosePaletteEntry*(card: var GraphicsCard; index: uint8) =
  ## The next levels are for this color and those after it.
  card.contents.paletteAt = 3 * index.int32

func addPaletteLevel*(card: var GraphicsCard; level: uint8) =
  ## The next level of red, green or blue.
  let at = card.contents.paletteAt mod card.contents.palette.len
  card.contents.palette[at] = level and (levels - 1)
  inc card.contents.paletteAt

func readStatus*(card: var GraphicsCard): uint32 =
  ## The program waits for the screen's retrace, so its bit has to come and go.
  card.contents.status = 9 - card.contents.status
  uint32(card.contents.status)
