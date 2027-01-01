## The photos behind the pages: which one is there, and what it looks like.

import std/[options, strutils]
import ../io/[bytes, game_files, pcx]
import ../sim/[calendar, random]
import ../ui/[areas, page, pictures]

type
  PhotoPicture = object
    ## A photo that fills the page, with the colors that go with it.
    picture*: PixelPicture
    palette*: Palette
  Photos* = ref object
    files: GameFiles
    chance*: Random ## takes one of several; nothing but the looks depends on it
    current*: string ## the file that is behind the pages now; "" for the program's own photo
    areFixed*: bool
      ## Other photos do not replace this one: as long as a match goes on, it is that of the ground.
    loaded: string ## the file of the picture below
    shown: PhotoPicture

const
  unusedPlace = '\x10' ## of the palette: such pixels have the color before it
  usualPhotos = Photo(series: usualPhotoStart, count: 48)
  tournamentPhotos = Photo(series: "INT_", count: 49)
  ownPhoto = staticRead("../../assets/photos/background.pcx")
    ## behind the pages as long as there is none of the game's

func readPhoto(data: string): PhotoPicture =
  ## Raises a `StoredError` if it is damaged.
  let photo = data.readPcx
  PhotoPicture(picture: PixelPicture(area: area(0, 0, photo.width, photo.height),
                                     pixels: photo.pixels.replace(unusedPlace, unusedPlace.pred)),
               palette: photo.colors.paletteOf)

proc newPhotos*(files: GameFiles; chance: Random): Photos =
  Photos(files: files, chance: chance, shown: ownPhoto.readPhoto)

proc has*(photos: Photos; photo: Photo): bool = photos.files.findPath(photo.file).isSome
  ## Is there such a file?

func isTournamentTime(today: Date): bool =
  ## Is it the summer of a World Cup or a European Championship?
  today.year mod 2 == 0 and (today.month == 6 or today.month == 7 and today.day < 16)

proc nameFile(photos: Photos; photo: Photo; today: Option[Date]): string =
  ## The file of a photo that a page wants; "" if any will do that is there already.
  func count(series: string): int = photos.files.findNames(series, photoEnding).len
  var photo = photo
  if photo.isAny:
    photo = if usualPhotoStart.count == 0: # 95/96 and 96/97 only have others of the grounds.
              Photo(series: olderPhotoStart, count: olderPhotoStart.count)
            elif today.isSome and today.get.isTournamentTime: tournamentPhotos
            else: usualPhotos
  if photo.count > 0: photo.series & $(photos.chance.below(photo.count) + 1) & photoEnding
  else: photo.file

proc choose*(photos: Photos; photo: Photo; today = none(Date)) =
  ## Let a photo be behind the pages from now on, if it is there and none is fixed.
  let file = photos.nameFile(photo, today)
  if file == "" or photos.files.findPath(file).isNone: return
  if photo.isAlwaysShown or not photos.areFixed: photos.current = file.toLowerAscii

proc useFiles*(photos: Photos; files: GameFiles) =
  ## Take them from another copy of the game from now on. If the current one is not there, any other
  ## is behind the pages until one of them wants its own.
  photos.files = files
  photos.loaded = ""
  if files.findPath(photos.current).isNone:
    photos.current = ""
    photos.shown = ownPhoto.readPhoto
    photos.choose(anyPhoto)

proc load*(photos: Photos): PhotoPicture =
  ## The current photo, or the program's own if it cannot be read. It is only read when it is
  ## another one than last time.
  if photos.loaded != photos.current:
    photos.loaded = photos.current
    photos.shown = try: photos.files.readIfPossible(photos.current).readPhoto
                   except StoredError: ownPhoto.readPhoto
  photos.shown

func readPitch(data: string): PixelPicture =
  ## A picture of the game's own begins with its width, height and depth.
  var cursor = Cursor(data: data)
  let (width, height) = (int(cursor.takeNumber(uint16)), int(cursor.takeNumber(uint16)))
  discard cursor.takeNumber(uint16)
  PixelPicture(area: area(0, 0, width, height), pixels: cursor.takeBytes(width * height))

proc loadPitch*(photos: Photos): PixelPicture =
  ## The picture of a pitch, for the upper left corner of the page.
  try: photos.files.readIfPossible(pitchFile).readPitch
  except StoredError: drawPitch()
