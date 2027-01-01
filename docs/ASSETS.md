# Assets

`assets/` has the fonts that the game is written in, a photo, comments on matches and the icon. The photo and the
comments are for when the player's folder does not have those of the original. All of them are built into the program.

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
| `larger.bdf` | 29 pixels | Adobe's Helvetica from X.org | its own |
| `subtitle.bdf` | 32 pixels | Bigelow & Holmes' Lucida Sans from X.org | its own |
| `title.bdf` | 32 pixels, bold | the same in bold | its own |
| `subtitle-more.bdf` | | Noto Sans Medium | OFL |
| `title-more.bdf` | | DejaVu Sans Bold | its own |
| `tiny-more.bdf` and four others | | Liberation Sans | OFL |

**No file or letter was taken from the original.** Many letters were drawn anew with the original's in view, and are
similar to them, but not the same. Only a few plain ones are the same, because there is hardly another way to draw them:
"!", "'", "I", "L", "f", "l", "r", "u", "[", "]" and the hyphen. The three small fonts also have many letters in common
with the original's, because Wine made its font to look like the one of Windows.

**The gaps between some letters follow the original.** In the four larger fonts most letters have as much room on their
left and right as in the original's. Each letter keeps its own width, so texts look as even as there and take about as
much room. An earlier version took over the widths instead, and then the gaps were uneven. The three small fonts keep
the gaps of their source. In `subtitle.bdf` and `title.bdf` a few digits are moved by a pixel, because the gaps of the
original's digits are uneven. The "1" is narrower there than the other digits, as these fonts never write columns of
numbers.

**The "6" and the "9" of `tiny.bdf` and `small.bdf` were drawn anew**, and so were the "2", "C", "G", "P", "R", "S" and
"k" of `small.bdf`, with the original's in view. These two digits of Wine have a straight slanted stroke, and now it is
a hook as in `medium.bdf`. Wine's "2" has a square curve, its "C" is narrow, its "S" is square, its "P" and "R" have a
large bowl, and the upper arm of its "k" is bent. The stroke in the middle of our "S" is flat and its ends are short,
while the original's has a step there and longer ends. The "y" of `tiny.bdf` was drawn anew too, one pixel wider and
with slanted strokes, as that of Wine looks like a narrow "u" with a tail. Its "&" is two pixels wider than that of Wine
and the original's, which look squeezed.

**Some letters of `large.bdf` were changed**, also with accents, to look like the original's. The "a", "e", "s" and "S"
of the source look like blocks. Its "v", "w", "x", "y", "N", "V", "W", "X", "Y" and "Z" are so narrow that their slanted
strokes are steep and uneven. The arms of its "k" are uneven too, and its apostrophe, hyphen, question mark and
exclamation mark are thin or narrow. Its "4" is wider than the other digits, which would leave large gaps between those.
The diagonal of its "2" is uneven, its "3" leans to the right and is narrow at its shoulders, its "5" is square, and its
"6" has a thin hook. The sides of its "C", "G", "O" and "Q" are straight for so long that they look flat, and the arm of
its "r" is short. All of these were drawn anew with the original's in view. The "b", "c", "d", "e", "g", "o", "p" and
"q" are wider at the top and the bottom than the original's, to look round. The upper halves of the "S" and the "s" are
the lower ones turned around, while those of the original are flatter. `tools/assets/make_fonts.py` has the drawings and
the rules.

**The letters of `larger.bdf` are two pixels lower than those of the source**, as X.org has no Helvetica with capitals
of 17 pixels. `tools/assets/make_fonts.py` takes two rows out of each letter where that shows least. In `large.bdf` and
`larger.bdf`, "Š", "Ž" and "Ÿ" are put together from plain letters and accents, because those of the source are smaller
than its other capitals. The "2", "5" and "!" of `larger.bdf` and `subtitle.bdf`, the "0", "3", "8", "R", "S", "V", "a",
"æ", "r" and "s" of `larger.bdf`, the "4" of `subtitle.bdf` and the "2" and "8" of `title.bdf` are drawn anew too: the
diagonals and the sides of the "V" were uneven, the curves square, the "R" narrow, the "S" slanted at its top left and
the "!" thin. So are the "k" and the "K" of `larger.bdf`, `subtitle.bdf` and `title.bdf`. Their arms go one pixel to the
side in each row and are equally thick all along, as in `large.bdf`, while those of the source and of the original have
steps. The "1" of `subtitle.bdf` and `title.bdf` has a slant at its top instead of a block, and the hyphen is as long as
in the original, which has almost a dash there.

**Some letters were changed for how they look on a small screen**, where each pixel can be seen. The "a" and the "e" of
`medium.bdf` have their stroke one row lower, where the original has it, and the "a" of `small.bdf` has it too, which
differs from the original. In both "a" the tail is connected better, and in that of `medium.bdf` the hook at the top
begins one pixel further right. The open ends of the "c" and the "e" of `medium.bdf` are shorter. The "r" of both fonts
and of `large.bdf` and the "t" of `small.bdf` are one pixel wider than the original's, because they looked too thin. In
the "6" and the "9" of `tiny.bdf` and `small.bdf` the hook is as round as the bowl, and leaves it without a corner. The
"C", "G", "O", "Q", "c", "h" and "n" of `medium.bdf` and the "b", "c", "d", "e", "g", "h", "m", "n", "o", "p", "q" and
"u" of `large.bdf` are rounder than the original's, and the "u" of `small.bdf` has no step at the bottom. The leg of the
"R" of `medium.bdf` is straight, as the original's looked wavy. Its "4" has a pointed top, and the bar is one row higher
than in Wine's, as in the original. The "C", "G", "O", "Q", "c" and "e" of `title.bdf` are rounder than the original's
too, and its "s" has no thin points at its ends, of which the upper one is round. Its "c" is as open as its "C". Its "G"
has a stroke that goes inward, as in the smaller fonts, which the original's does not have. Its stem is one pixel
thinner below that. Its "t" has the stem in the middle of the stroke across it, as in the original. The nub of its "1"
is three pixels high, and two in the original. In the letters of `title.bdf` with a stem and a curve, such as "m" and
"p", there was a hole of one pixel at the top or the bottom, which is filled now.

**In four of the fonts the program puts one more pixel between some letters**, such as the "y" and "w" of "Haywood",
because their slanted strokes would touch. The original does not do that. `lettersWithGaps` in `src/io/fonts.nim` has
the letters.

**The files with `-more` in their names** have letters that the other fonts lack, and the program looks there when
one is missing. They are files of their own because the Open Font License asks for that: letters under it must not be
passed on under another license, such as Wine's.

### Letters

These languages can be written. "More" says that the letters are in the file with `-more` in its name. The program
shows a question mark for a letter that is in neither file.

| | tiny, small, medium | the four larger ones |
|---|---|---|
| Polish, Czech, Slovak, Hungarian, Slovene, Croatian | yes | yes |
| Turkish, Estonian, Latvian, Lithuanian | yes | yes |
| Romanian with commas below (ș, ț), Maltese, Esperanto, Welsh | more | yes |
| Greek, Russian, Ukrainian, Bulgarian, Serbian | yes | more |
| Kazakh | more | more |
| Vietnamese | more | more |
| Hebrew, Arabic, Chinese, Japanese, Korean | no | no |

Some capitals with two marks above each other, such as Ẫ, are higher than the room for a row in `large.bdf`,
`larger.bdf` and `subtitle.bdf`. The program lets them reach into the row above, by up to four pixels.

### Where they are from

- **Wine.** `sources/ms_sans_serif.sfd` is `fonts/ms_sans_serif.sfd` of the [Wine project](https://www.winehq.org),
  unchanged. Copyright (C) 2004 Huw D M Davies, Dmitry Timoshkov; copyright (c) 1993-2026 the Wine project authors. It
  is free software under the GNU Lesser General Public License, version 2.1 or any later version: `LGPL-2.1.txt`.
- **X.org.** `sources/helvR14.bdf` and `helvR18.bdf` are Adobe's Helvetica for 100 dots per inch, unchanged, from
  [X.org](https://gitlab.freedesktop.org/xorg/font/adobe-100dpi). Copyright 1984-1989, 1994 Adobe Systems
  Incorporated; copyright 1988, 1994 Digital Equipment Corporation. Everybody may use, copy, change, distribute and
  sell it, as long as the notice in `helvetica-COPYING.txt` comes along.
- **Lucida Sans.** `sources/luRS18.bdf` is from X.org's
  [fonts for 100 dots per inch](https://gitlab.freedesktop.org/xorg/font/bh-100dpi) and `sources/luBS24.bdf` from
  [those for 75](https://gitlab.freedesktop.org/xorg/font/bh-75dpi), both unchanged. (c) Copyright Bigelow & Holmes
  1986, 1985. Lucida is a registered trademark of Bigelow & Holmes. (c) Copyright 1989 Sun Microsystems, Inc. Sun
  design patents pending in the U.S. and foreign countries. OPEN LOOK is a trademark of AT&T. Used by written permission
  of the owners. Everybody may use them in individual and commercial software: `lucida-LEGALNOTICE.txt`. It asks for
  these notices. It does not say whether the fonts may be changed, but Debian and Fedora distribute them too. If that
  should ever be a problem, DejaVu Sans Bold and Noto Sans Medium can write the titles instead.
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

All of these but Lucida's say that a changed font may be passed on as a part of free software. Four conditions matter
here. A font must not be sold by itself. A changed Liberation font must not have "Liberation" in its name, and a changed
DejaVu font neither "Bitstream", "Vera", "Tavmjong Bah" nor "Arev". Only unchanged letters may be called "Lucida". So
our files are named after their size. And a font under the Open Font License stays under it: these `.bdf` files are not
under the license of ChampyToo.

### Making them

`tools/assets/make_fonts.py` writes all `.bdf` files. It needs the three `.ttf` files in one folder, and a copy of the
original for the gaps between its letters:

```sh
python3 -m pip install pillow==13.0.0
python3 tools/assets/make_fonts.py FOLDER cm9798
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
python3 tools/assets/convert_photo.py PICTURE assets/photos/background.pcx 1 0.85
```

Another photo can replace it in the same way.

## Comments

`assets/match_comments.txt` was written for ChampyToo and has the same license as the code.

## Spoken commentary

`assets/spoken_names.txt` says which recording of Championship Manager 2 has the name of which team. It has no
recordings, only the names of their files. It was put together from the lists of the versions for 95/96 and 96/97 and
the names in 97/98. The list of 95/96 had the Croatian clubs mixed up, which is corrected.

`assets/extra_comments.txt` says when the comments fit that were recorded, but never used. It was written for ChampyToo
and has the same license as the code. It only has the names of files too.

## Names of countries

`assets/foreign_names.txt` has the French and Italian names of countries and regions in the databases of Championship
Manager 2, with the English ones. It was put together from those databases.

## Icon

`assets/icon/` has a football, once for each kind of system. `football.png` there is for a line of text in a document,
such as `<img src="assets/icon/football.png" height="20">`. The original has a football too: the pointer turns into one
while the game is busy. This one was drawn for ChampyToo. `tools/assets/make_icon.py` has the drawing, which has the
same license as the code. To make the files again after a change:

```sh
python3 -m pip install pillow==13.0.0
python3 tools/assets/make_icon.py assets/icon
```
