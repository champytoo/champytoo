# Assets

`assets/` has fonts, a photo and comments on matches. ChampyToo uses them when the player's folder does not have those
of the original. They are built into the program. Nothing in `assets/` was taken from the original or drawn from it.

Some of these files were made by others. This page says who made them, where they are from, which license they have, and
how they were changed. Please add the same for each new file. Only take a file if its own license says that it may be
changed and passed on. Whoever passes on the program has to add the two license texts in `assets/fonts/`.

## Fonts

The game is written in the seven fonts `MY1.FNT` to `MY7.FNT` of the player's copy. Those belong to others, so they are
not here. For each one that is missing, `src/ui/game_fonts.nim` takes one of these, which has nearly the same size:

| File | Instead of | From |
|---|---|---|
| `tiny.bdf` | `MY1`, 13 pixels | Wine |
| `small.bdf` | `MY2`, 16 pixels | Wine |
| `medium.bdf` | `MY3`, 20 pixels | Wine |
| `helvR14.bdf` | `MY4`, 24 pixels | X.org |
| `helvR18.bdf` | `MY5`, 29 pixels | X.org |
| `helvB18.bdf` | `MY6`, 32 pixels, and `MY7`, 32 pixels and bolder | X.org |

**Wine.** `ms_sans_serif.sfd` is the file `fonts/ms_sans_serif.sfd` of the [Wine project](https://www.winehq.org), and
it is unchanged. Copyright (C) 2004 Huw D M Davies, Dmitry Timoshkov; copyright (c) 1993-2026 the Wine project authors.
It is free software under the GNU Lesser General Public License, version 2.1 or any later version: see
`assets/fonts/LGPL-2.1.txt`. The files `tiny.bdf`, `small.bdf` and `medium.bdf` have the same letters in another format:

```sh
python3 tools/convert_fonts.py
```

**X.org.** The three `helv` files are Adobe's Helvetica for 100 dots per inch, and they are unchanged. They are from
[X.org](https://gitlab.freedesktop.org/xorg/font/adobe-100dpi). Copyright 1984-1989, 1994 Adobe Systems Incorporated;
copyright 1988, 1994 Digital Equipment Corporation. Everybody may use, copy, change, distribute and sell them, as long
as the notice in `assets/fonts/helvetica-COPYING.txt` comes along.

### Letters

So far the program only uses the letters of Windows-1252. The files also have letters beyond Western Europe, which
translations will need:

| | The three from Wine | The three from X.org |
|---|---|---|
| Polish, Czech, Slovak, Hungarian, Slovene, Croatian | yes | yes |
| Turkish, Estonian, Latvian, Lithuanian | yes | yes |
| Romanian | only with cedillas (ş, ţ), not with commas below (ș, ț) | yes |
| Maltese, Esperanto, Welsh | no | yes |
| Greek, Russian, Ukrainian, Bulgarian, Serbian | yes | no |
| Vietnamese, Hebrew, Arabic | no | no |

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
