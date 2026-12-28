## Opening a page of the original on a photo.

import std/options
import io/texts
import original_saves/[game_reader, original_memory]
import sim/lists
import ui/[ground_photos, page]
import computer, disk, layout, processor

const
  openOn = 0x14D48'u32 ## with the name of a file; with none, it chooses a photo by chance
  currentPhoto = 0x97F400'u32.listed
  randomNumber = 0x1E3C8'u32
  photoStaysAt = 0xA44981'u32.listed ## whether all pages have the photo of the match behind them

type KeptPhoto* = distinct string ## the photo that was behind a page

func keepPhoto*(memory: OriginalMemory): KeptPhoto =
  ## Remember which photo is behind the pages now, for `bringBack`.
  KeptPhoto(memory.readText(currentPhoto))

proc bringBack*(memory: OriginalMemory; photo: KeptPhoto) =
  memory.writeBytes(currentPhoto, string(photo) & "\0")

proc openPage*(computer: Computer; photo: Photo) =
  ## Begin a new page.
  var place = textPlace
  if photo.isAny: computer.memory.writeBytes(place, "\0")
  elif photo.count > 0:
    let number = computer.call(randomNumber, {eax: photo.count}) + 1
    computer.memory.writeBytes(place, photo.series & $number & ".pcx\0")
  elif photo.file != "" and photo.isAlwaysShown:
    place = currentPhoto
    computer.memory.writeBytes(place, photo.file & "\0")
  elif photo.file != "": computer.memory.writeBytes(place, photo.file & "\0")
  else: place = currentPhoto
  computer.call(openOn, {eax: int(place)})

proc keepBehindPages*(memory: OriginalMemory; isKept: bool) =
  ## Let the photo that is there now stay, whatever pages choose for a club.
  memory.write(photoStaysAt, uint8(ord(isKept)))

proc chooseGround*(computer: Computer; club: ClubId) =
  ## Put the ground of a club behind the pages from now on, if there is a photo of it.
  let memory = computer.memory
  if memory.read(photoStaysAt, uint8) != 0: return
  for name in memory.readClub(club).groundPhotos:
    if computer.disk.findPath(name.encode).isSome:
      memory.bringBack(KeptPhoto(name.encode))
      return
