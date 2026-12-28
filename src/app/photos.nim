## The photos behind the pages: which one is there, and what it looks like.

import std/[options, strutils]
import ../io/[bytes, game_files, pcx]
import ../sim/[calendar, random]
import ../ui/[areas, page, palettes, pictures, plain_pitch]

type
  PhotoPicture* = object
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
  ending = ".pcx"
  logoName = "silogo" ## which keeps the colors of its file
  usualPhotos = Photo(series: "GEN_", count: 48)
  tournamentPhotos = Photo(series: "INT_", count: 49)
  pitchFile = "pitch.gfx"
  ownPhoto = staticRead("../../assets/photos/background.pcx")
    ## behind the pages as long as there is none of the game's
  blockHead = 6 ## a picture of the game's own begins with its width, height and depth

func readPhoto(data: string; isFaded: bool): PhotoPicture =
  let photo = data.readPcx
  PhotoPicture(picture: PixelPicture(area: area(0, 0, photo.width, photo.height),
                                     pixels: photo.pixels.replace(unusedPlace, unusedPlace.pred)),
               palette: photo.colors.paletteOf(isFaded))

proc newPhotos*(files: GameFiles; chance: Random): Photos =
  Photos(files: files, chance: chance, shown: ownPhoto.readPhoto(isFaded = true))

proc has*(photos: Photos; photo: Photo): bool = photos.files.findPath(photo.file).isSome
  ## Is there such a file?

proc useFiles*(photos: Photos; files: GameFiles) =
  ## Take them from another copy of the game from now on.
  photos.files = files
  photos.loaded = ""
  if files.findPath(photos.current).isNone:
    photos.current = ""
    photos.shown = ownPhoto.readPhoto(isFaded = true)

func isTournamentTime(today: Date): bool =
  ## Is it the summer of a World Cup or a European Championship?
  today.year mod 2 == 0 and (today.month == 6 or today.month == 7 and today.day < 16)

proc nameFile(photos: Photos; photo: Photo; today: Option[Date]): string =
  ## The file of a photo that a page wants; "" if any will do that is there already.
  var photo = photo
  if photo.isAny:
    photo = if today.isSome and today.get.isTournamentTime: tournamentPhotos else: usualPhotos
  if photo.count > 0: photo.series & $(photos.chance.below(photo.count) + 1) & ending
  else: photo.file

proc choose*(photos: Photos; photo: Photo; today = none(Date)) =
  ## Let a photo be behind the pages from now on, if it is there and none is fixed.
  let file = photos.nameFile(photo, today)
  if file == "" or photos.files.findPath(file).isNone: return
  if photo.isAlwaysShown or not photos.areFixed: photos.current = file

proc load*(photos: Photos): PhotoPicture =
  ## The current photo. It is only read when it is another one than last time.
  let path = photos.files.findPath(photos.current)
  if photos.loaded != photos.current and path.isSome:
    photos.shown = readFile(path.get).readPhoto(logoName notin photos.current.toLowerAscii)
    photos.loaded = photos.current
  photos.shown

proc loadPitch*(photos: Photos): PixelPicture =
  ## The picture of a pitch, for the upper left corner of the page.
  let path = photos.files.findPath(pitchFile)
  if path.isNone: return drawPitch()
  let data = readFile(path.get)
  let (width, height) = (int(data.read(0, uint16)), int(data.read(2, uint16)))
  PixelPicture(area: area(0, 0, width, height),
               pixels: data[blockHead ..< blockHead + width * height])
