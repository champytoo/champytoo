## Opening a page of the original on a photo.

import ../ui/page
import computer, guest_memory, layout, processor

const
  openOn = 0x14D48'u32 ## with the name of a file; with none, it chooses a photo by chance
  currentPhoto = 0x97F400'u32.listed
  randomNumber = 0x1E3C8'u32

type KeptPhoto* = distinct string ## the photo that was behind a page

func keepPhoto*(memory: GuestMemory): KeptPhoto =
  ## Remember which photo is behind the pages now, for `bringBack`.
  KeptPhoto(memory.readText(currentPhoto))

proc bringBack*(memory: GuestMemory; photo: KeptPhoto) =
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
