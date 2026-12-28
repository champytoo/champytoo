# Assets

`assets/` has the fonts that the game is written in, a photo and comments on matches. The photo and the comments are for
when the player's folder does not have those of the original. All of them are built into the program.

Some of these files were made by others. This page says who made them, where they are from, which license they have, and
how they were changed. Please add the same for each new file. Only take a file if its own license says that it may be
changed and passed on. Whoever passes on the program has to add the license texts in `assets/fonts/`.

## Fonts

The pages of the original were laid out by hand for its own seven fonts. Those belong to others, so they are not here,
and ChampyToo does not read them from the player's copy either. It has these instead:

| File | Size | From | License |
|---|---|---|---|
| `tiny.bdf` | 13 pixels | Wine | LGPL |
| `small.bdf` | 16 pixels | Wine | LGPL |
| `medium.bdf` | 20 pixels | Wine | LGPL |
| `large.bdf` | 24 pixels | Adobe's Helvetica from X.org | its own |
| `larger.bdf` | 29 pixels | Liberation Sans, drawn at 24 pixels | OFL |
| `subtitle.bdf` | 32 pixels | Noto Sans Medium, drawn at 25 pixels | OFL |
| `title.bdf` | 32 pixels, bold | DejaVu Sans Bold, drawn at 23 pixels | its own |
| `tiny-more.bdf` and three others | | Liberation Sans | OFL |

**No letter was drawn from the original, but some widths follow it.** In `large.bdf` and `larger.bdf` most letters are
as wide as in the original's fonts, and stand at the same place within that width. A letter that needs more room is
wider. So nearly all names fit where they did, and the gaps between letters are even. The shapes are those of Helvetica
and Liberation Sans. The other five fonts keep the widths of their sources.

**The files with `-more` in their names** have letters that the first four fonts lack. The program does not use them
yet. They are files of their own because the Open Font License asks for that: letters under it must not be passed on
under another license, such as Wine's.

### Letters

So far the program only uses the letters of Windows-1252, for Western Europe. The files have more, for translations.
"More" says that the letters are in the file with `-more` in its name:

| | tiny, small, medium | large | larger, subtitle, title |
|---|---|---|---|
| Polish, Czech, Slovak, Hungarian, Slovene, Croatian | yes | yes | yes |
| Turkish, Estonian, Latvian, Lithuanian | yes | yes | yes |
| Romanian with commas below (ș, ț), Maltese, Esperanto, Welsh | more | yes | yes |
| Greek, Russian, Ukrainian, Bulgarian, Serbian | yes | more | yes |
| Kazakh | more | more | yes |
| Vietnamese | more | more | yes |
| Hebrew, Arabic, Chinese, Japanese, Korean | no | no | no |

Some capitals with two marks above each other, such as Ẫ, are higher than the room for a row in `large.bdf` and
`subtitle.bdf`. The program cuts them off at the top, up to three pixels.

### Where they are from

- **Wine.** `sources/ms_sans_serif.sfd` is `fonts/ms_sans_serif.sfd` of the [Wine project](https://www.winehq.org),
  unchanged. Copyright (C) 2004 Huw D M Davies, Dmitry Timoshkov; copyright (c) 1993-2026 the Wine project authors. It
  is free software under the GNU Lesser General Public License, version 2.1 or any later version: `LGPL-2.1.txt`.
- **X.org.** `sources/helvR14.bdf` is Adobe's Helvetica for 100 dots per inch, unchanged, from
  [X.org](https://gitlab.freedesktop.org/xorg/font/adobe-100dpi). Copyright 1984-1989, 1994 Adobe Systems
  Incorporated; copyright 1988, 1994 Digital Equipment Corporation. Everybody may use, copy, change, distribute and
  sell it, as long as the notice in `helvetica-COPYING.txt` comes along.
- **Liberation Sans** 2.1.5, `LiberationSans-Regular.ttf`, from
  [its own project](https://github.com/liberationfonts/liberation-fonts/releases/tag/2.1.5). Copyright (c) 2010 Google
  Corporation; copyright (c) 2012 Red Hat, Inc. SIL Open Font License 1.1: `Liberation-LICENSE.txt`.
- **Noto Sans** 2.015, `NotoSans/hinted/ttf/NotoSans-Medium.ttf`, from
  [its own project](https://github.com/notofonts/latin-greek-cyrillic/releases/tag/NotoSans-v2.015). Copyright 2022 The
  Noto Project Authors. SIL Open Font License 1.1: `Noto-OFL-1.1.txt`.
- **DejaVu Sans** 2.37, `DejaVuSans-Bold.ttf`, from
  [its own project](https://github.com/dejavu-fonts/dejavu-fonts/releases/tag/version_2_37). Copyright (c) 2003
  Bitstream, Inc.; copyright (c) 2006 Tavmjong Bah; its later changes are in the public domain. Everybody may use,
  change and pass it on, with the notices in `DejaVu-LICENSE.txt`.

All of these allow a changed font to be passed on as a part of free software. Three conditions matter here. A font must
not be sold by itself. A changed Liberation font must not have "Liberation" in its name, and a changed DejaVu font
neither "Bitstream", "Vera", "Tavmjong Bah" nor "Arev". So our files are named after their size. And a font under the
Open Font License stays under it: these `.bdf` files are not under the license of ChampyToo.

### Making them

`tools/make_fonts.py` writes all `.bdf` files. It needs the three `.ttf` files in one folder, and a copy of the original
for the widths of its letters:

```sh
python3 -m pip install pillow==13.0.0
python3 tools/make_fonts.py FOLDER cm9798-official
```

## Photo

`assets/photos/background.pcx` stands behind the pages when there is no photo of the original. It is "Goalposts in the
mist at Brastad Arena" by W.carter, taken on 10 September 2019, from
[Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Goalposts_in_the_mist_at_Brastad_Arena.jpg). Its author has
given up all rights to it under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The page at Wikimedia
Commons said so on 28 December 2026.

It has the size and the number of colors of the original's photos. It is a little darker than the source, so that texts
are easier to read on it. This command made it out of a copy that is 1280 pixels wide:

```sh
python3 tools/convert_photo.py PICTURE assets/photos/background.pcx 1 0.85
```

Another photo can replace it in the same way.

## Comments

`assets/match_comments.txt` was written for ChampyToo and has the same license as the code.
