#!/usr/bin/env python3
"""Make the fonts in assets/fonts/ out of the free ones that they come from.

    python3 -m pip install pillow==13.0.0
    python3 tools/assets/make_fonts.py SOURCES cm9798

SOURCES is a folder with the three TrueType fonts that docs/ASSETS.md names. The other sources are
in assets/fonts/sources/. The second folder is a copy of the original: in the four larger fonts the
gaps around the letters are as wide as there. Its letters are only measured.

Another version of Pillow, or of the FreeType within it, can draw some letters a little differently.
"""
import base64
import re
import struct
import sys
import unicodedata
from itertools import combinations
from pathlib import Path
from types import MappingProxyType
from PIL import Image, ImageDraw, ImageFont

TARGET = Path(__file__).parents[2] / 'assets' / 'fonts'
WINE = 'sources/ms_sans_serif.sfd'
HELVETICA, LARGER_HELVETICA = 'sources/helvR14.bdf', 'sources/helvR18.bdf'
LUCIDA, BOLD_LUCIDA = 'sources/luRS18.bdf', 'sources/luBS24.bdf'
LIBERATION, NOTO, DEJAVU = 'LiberationSans-Regular.ttf', 'NotoSans-Medium.ttf', 'DejaVuSans-Bold.ttf'
WINDOWS = {ord(letter) for letter in bytes(range(32, 256)).decode('cp1252', 'ignore')}
DIGITS = [ord(digit) for digit in '0123456789']
LETTERS = sorted(WINDOWS | {  # those of Latin, Greek and Cyrillic, for translations
    number for start, end in ((0x100, 0x24F), (0x259, 0x259), (0x37A, 0x3FF), (0x400, 0x52F), (0x1E00, 0x1EFF),
                              (0x2010, 0x2027), (0x2030, 0x203A), (0x20A0, 0x20BF), (0x2116, 0x2116))
    for number in range(start, end + 1) if unicodedata.category(chr(number))[0] not in 'CMZ'})
NOTICES = {
    WINE: '''Copyright (C) 2004 Huw D M Davies, Dmitry Timoshkov
Copyright (c) 1993-2026 the Wine project authors

This font is free software; you can redistribute it and/or modify it under the terms of the GNU
Lesser General Public License as published by the Free Software Foundation; either version 2.1 of
the License, or (at your option) any later version. It comes without any warranty. See
LGPL-2.1.txt.''',
    HELVETICA: '''Copyright 1984-1989, 1994 Adobe Systems Incorporated.
Copyright 1988, 1994 Digital Equipment Corporation.

For the permission to use, copy, modify, distribute and sell it see helvetica-COPYING.txt.''',
    LUCIDA: '''(c) Copyright 1989 Sun Microsystems, Inc. Sun design patents pending in the U.S. and foreign
countries. OPEN LOOK is a trademark of AT&T. Used by written permission of the owners.

(c) Copyright Bigelow & Holmes 1986, 1985. Lucida is a registered trademark of Bigelow & Holmes.

The room around the letters was changed, so this font must not have that name. For the permission to
use it see lucida-LEGALNOTICE.txt.''',
    LIBERATION: '''Digitized data copyright (c) 2010 Google Corporation.
Copyright (c) 2012 Red Hat, Inc.

This Font Software is licensed under the SIL Open Font License, Version 1.1. See
Liberation-LICENSE.txt.''',
    NOTO: '''Copyright 2022 The Noto Project Authors (https://github.com/notofonts/latin-greek-cyrillic)

This Font Software is licensed under the SIL Open Font License, Version 1.1. See
Noto-OFL-1.1.txt.''',
    DEJAVU: '''Copyright (c) 2003 by Bitstream, Inc. All Rights Reserved.
Copyright (c) 2006 by Tavmjong Bah. All Rights Reserved.

For the permission to use, copy, modify and distribute it see DejaVu-LICENSE.txt,
which also has the terms of both.'''}
NOTICES[LARGER_HELVETICA], NOTICES[BOLD_LUCIDA] = NOTICES[HELVETICA], NOTICES[LUCIDA]

# Letters that are drawn anew, for each font. `docs/ASSETS.md` says what was wrong with those of its source.
TINY_DRAWINGS = {'&': '''
..##...
.#..#..
.#..#..
..##...
.#.#..#
#...##.
#...##.
.###..#''', '6': '''
.###.
#...#
#....
#....
####.
#...#
#...#
#...#
.###.''', '9': '''
.###.
#...#
#...#
#...#
.####
....#
....#
#...#
.###.''', 'y': '''
#...#
#...#
.#.#.
.#.#.
..#..
..#..
.#...
#....'''}
SMALL_DRAWINGS = {'u': '''
#...#
#...#
#...#
#...#
#...#
#...#
.####''', 'r': '''
#.##
##..
#...
#...
#...
#...
#...''', 't': '''
.#..
.#..
####
.#..
.#..
.#..
.#..
.#..
..##''', 'a': '''
.####..
#....#.
.....#.
.#####.
#....#.
#...##.
.###.##''', 'æ': '''
.####.####.
#....#....#
.....#....#
.##########
#....#.....
#....#....#
.####.####.''', '2': '''
.###.
#...#
....#
....#
...#.
..#..
.#...
#....
#....
#####''', '6': '''
.###.
#...#
#....
#....
####.
#...#
#...#
#...#
#...#
.###.''', '9': '''
.###.
#...#
#...#
#...#
#...#
.####
....#
....#
#...#
.###.''', 'C': '''
...#####.
..#.....#
.#.......
.#.......
.#.......
.#.......
.#.......
.#.......
..#.....#
...#####.''', 'G': '''
..####..
.#....#.
#......#
#.......
#.......
#....###
#......#
#......#
.#....#.
..####..''', 'P': '''
######..
#.....#.
#......#
#......#
#......#
#.....#.
######..
#.......
#.......
#.......''', 'R': '''
.######...
.#.....#..
.#......#.
.#......#.
.#.....#..
.######...
.#.....#..
.#......#.
.#......#.
.#.......#''', 'k': '''
#.....
#.....
#.....
#....#
#...#.
#..#..
###...
#..#..
#...#.
#....#''', 'S': '''
.#####.
#.....#
#......
#......
.#####.
......#
......#
......#
#.....#
.#####.'''}

SMALL_DRAWINGS['а'] = SMALL_DRAWINGS['a']  # the Cyrillic one
MEDIUM_DRAWINGS = {'a': '''
..####..
.#....#.
......#.
......#.
.######.
#.....#.
#.....#.
#....##.
.####.##''', 'c': '''
..####.
.#....#
#......
#......
#......
#......
#......
.#....#
..####.''', 'e': '''
..###..
.#...#.
#.....#
#.....#
#######
#......
#......
.#....#
..####.''', 'h': '''
#......
#......
#......
#.####.
##....#
#.....#
#.....#
#.....#
#.....#
#.....#
#.....#
#.....#''', 'n': '''
#.####.
##....#
#.....#
#.....#
#.....#
#.....#
#.....#
#.....#
#.....#''', 'r': '''
#.###
##...
#....
#....
#....
#....
#....
#....
#....''', 'æ': '''
.#####..###..
#.....##...#.
......#.....#
......#.....#
.############
#.....#......
#.....#......
#.....##....#
.#####..####.''', 'œ': '''
..###...###..
.#...#.#...#.
#.....#.....#
#.....#.....#
#.....#######
#.....#......
#.....#......
.#...#.#....#
..###...####.''', 'C': '''
...#####..
..#.....#.
.#.......#
.#........
#.........
#.........
#.........
#.........
.#........
.#.......#
..#.....#.
...#####..''', 'R': '''
######...
#.....#..
#......#.
#......#.
#......#.
#.....#..
######...
#.....#..
#......#.
#......#.
#......#.
#......#.''', 'G': '''
...####....
..#....#...
.#......#..
.#.......#.
#..........
#..........
#.....####.
#........#.
.#.......#.
.#......##.
..#....#.#.
...####..#.''', 'O': '''
...####...
..#....#..
.#......#.
.#......#.
#........#
#........#
#........#
#........#
.#......#.
.#......#.
..#....#..
...####...''', 'Q': '''
...####...
..#....#..
.#......#.
.#......#.
#........#
#........#
#........#
#........#
.#...#..#.
.#....#.#.
..#....#..
...####.#.
.........#''', 'x': '''
#.....#
.#...#.
..#.#..
..#.#..
...#...
..#.#..
..#.#..
.#...#.
#.....#''', '4': '''
.....#.
....##.
...#.#.
...#.#.
..#..#.
..#..#.
.#...#.
.#...#.
#######
.....#.
.....#.
.....#.'''}
# The same in Cyrillic and Greek.
for letter, alike in {'a': 'а', 'c': 'с', 'e': 'е', 'x': 'х', 'C': 'С', 'O': 'ОΟ'}.items():
    MEDIUM_DRAWINGS.update(dict.fromkeys(alike, MEDIUM_DRAWINGS[letter]))

LARGE_DRAWINGS = {'C': '''
....#####...
..#########.
.###......##
.##.......##
##..........
##..........
##..........
##..........
##..........
##..........
.##.......##
.###......##
..#########.
....#####...''', 'G': '''
....######...
..##########.
.###......##.
.##........##
##.........##
##...........
##...........
##......#####
##......#####
##.........##
.##........##
.###......###
..###########
....######.##''', 'O': '''
....#####....
..#########..
.###.....###.
.##.......##.
##.........##
##.........##
##.........##
##.........##
##.........##
##.........##
.##.......##.
.###.....###.
..#########..
....#####....''', 'Q': '''
....#####....
..#########..
.###.....###.
.##.......##.
##.........##
##.........##
##.........##
##.........##
##.........##
##.....##..##
.##....##.##.
.###....####.
..#########..
....#####.##.
..........##.''', 'r': '''
##.###
##.###
###...
##....
##....
##....
##....
##....
##....
##....''', 'a': '''
..####...
.######..
##...###.
......##.
...#####.
.####.##.
##....##.
##...###.
#########
.####..##''', 'e': '''
..#####..
.#######.
.##...##.
##.....##
#########
#########
##.......
.##....##
.#######.
..#####..''', 'o': '''
..#####..
.#######.
.##...##.
##.....##
##.....##
##.....##
##.....##
.##...##.
.#######.
..#####..''', 'h': '''
##......
##......
##......
##......
##.###..
#######.
###...##
##....##
##....##
##....##
##....##
##....##
##....##
##....##''', 'm': '''
##.###...###..
#############.
###...###...##
##....##....##
##....##....##
##....##....##
##....##....##
##....##....##
##....##....##
##....##....##''', 'n': '''
##.###..
#######.
###...##
##....##
##....##
##....##
##....##
##....##
##....##
##....##''', 'u': '''
##....##
##....##
##....##
##....##
##....##
##....##
##....##
##...###
.#######
..###.##''', 's': '''
..####..
.######.
##....##
##......
.#####..
..#####.
......##
##....##
.######.
..####..''', 'v': '''
##.....##
##.....##
.##...##.
.##...##.
.##...##.
..##.##..
..##.##..
..#####..
...###...
...###...''', 'w': '''
##....##....##
##....##....##
##....##....##
.##..####..##.
.##..####..##.
.##.##..##.##.
..####..####..
..####..####..
...##....##...
...##....##...''', 'x': '''
##.....##
###...###
.###.###.
..#####..
...###...
...###...
..#####..
.###.###.
###...###
##.....##''', 'y': '''
##.....##
##.....##
.##...##.
.##...##.
.##...##.
..##.##..
..##.##..
..#####..
...###...
...###...
...##....
..###....
####.....
###......''', 'N': '''
###.......##
####......##
####......##
##.##.....##
##.###....##
##..##....##
##...##...##
##...##...##
##....##..##
##....###.##
##.....##.##
##......####
##......####
##.......###''', 'V': '''
##.......##
##.......##
.##.....##.
.##.....##.
.##.....##.
..##...##..
..##...##..
..##...##..
...##.##...
...##.##...
...##.##...
....###....
....###....
....###....''', 'W': '''
##......##......##
##......##......##
##.....####.....##
.##....####....##.
.##....####....##.
.##...##..##...##.
..##..##..##..##..
..##..##..##..##..
..##..##..##..##..
...####....####...
...####....####...
...####....####...
....##......##....
....##......##....''', 'X': '''
###.......###
.###.....###.
.###.....###.
..###...###..
...###.###...
....#####....
.....###.....
.....###.....
....#####....
...###.###...
..###...###..
.###.....###.
.###.....###.
###.......###''', 'Y': '''
##......##
##......##
.##....##.
.##....##.
..##..##..
..##..##..
...####...
...####...
....##....
....##....
....##....
....##....
....##....
....##....''', 'Z': '''
############
############
.........###
........###.
.......###..
......###...
.....###....
....###.....
...###......
..###.......
.###........
###.........
############
############''', 'k': '''
##......
##......
##......
##......
##....##
##...##.
##..##..
##.##...
####....
####....
##.##...
##..##..
##...##.
##....##''', "'": '''
##
##
##
##''', '-': '''
######
######''', '?': '''
..#####..
.#######.
###...###
##.....##
......###
.....###.
....###..
....##...
....##...
....##...
.........
.........
....##...
....##...''', 'S': '''
...####...
.########.
###....###
##......##
##........
###.......
.######...
...######.
.......###
........##
##......##
###....###
.########.
...####...''', '!': '''
##
##
##
##
##
##
##
##
##
##
..
..
##
##''', '4': '''
.....##.
....###.
...####.
...####.
..##.##.
.##..##.
.##..##.
##...##.
########
########
.....##.
.....##.
.....##.''', '2': '''
..####..
.######.
##....##
##....##
......##
.....###
....###.
..####..
.###....
.##.....
##......
########
########''', '5': '''
.#######
.#######
.##.....
##......
######..
#######.
##...###
......##
......##
##....##
###..###
.######.
..####..''', '3': '''
..####..
.######.
###..###
##....##
......##
.....##.
...####.
...#####
......##
##....##
###..###
.######.
..####..''', '6': '''
..####..
.######.
.##..##.
##....##
##......
##.###..
#######.
###..##.
##....##
##....##
.##..##.
.######.
..####..''', 'b': '''
##.......
##.......
##.......
##.......
##.####..
########.
###...##.
##.....##
##.....##
##.....##
##.....##
###...##.
########.
##.####..''', 'p': '''
##.####..
########.
###...##.
##.....##
##.....##
##.....##
##.....##
###...##.
########.
##.####..
##.......
##.......
##.......
##.......''', 'd': '''
.......##
.......##
.......##
.......##
..####.##
.########
.##...###
##.....##
##.....##
##.....##
##.....##
.##...###
.########
..####.##''', 'q': '''
..####.##
.########
.##...###
##.....##
##.....##
##.....##
##.....##
.##...###
.########
..####.##
.......##
.......##
.......##
.......##''', 'g': '''
..####.##
.########
.##...###
##.....##
##.....##
##.....##
##.....##
.##...###
.########
..####.##
.......##
.##...##.
.#######.
..#####..''', 'c': '''
..#####.
.#######
.##...##
##......
##......
##......
##......
.##...##
.#######
..#####.'''}

LARGER_DRAWINGS = {'r': '''
##..##
##.###
####..
###...
##....
##....
##....
##....
##....
##....
##....
##....''', 'V': '''
##...........##
###.........###
.##.........##.
.##.........##.
.###.......###.
..##.......##..
..##.......##..
..###.....###..
...##.....##...
...##.....##...
...###...###...
....##...##....
....##...##....
....###.###....
.....##.##.....
.....#####.....
......###......''', 'R': '''
###########....
#############..
##.........##..
##..........##.
##..........##.
##..........##.
##..........##.
##.........##..
#############..
############...
##.......###...
##........###..
##.........##..
##.........###.
##..........##.
##..........###
##...........##''', '2': '''
...#####...
.#########.
.###...###.
###.....###
##.......##
.........##
........###
.......###.
.....#####.
....####...
...###.....
..###......
.###.......
.##........
##.........
###########
###########''', '!': '''
##
##
##
##
##
##
##
##
##
##
##
##
##
..
..
##
##''', '5': '''
..#########
..#########
..##.......
.##........
.##........
.##........
.#######...
#########..
##.....###.
........###
.........##
.........##
.........##
##......###
###....###.
.#########.
...#####...''', '8': '''
....###....
..#######..
..##...##..
.##.....##.
.##.....##.
.##.....##.
..##...##..
..#######..
..#######..
.###...###.
.##.....##.
##.......##
##.......##
###.....###
.###...###.
.#########.
...#####...''', '0': '''
....###....
..#######..
.###...###.
###.....###
##.......##
##.......##
##.......##
##.......##
##.......##
##.......##
##.......##
##.......##
##.......##
###.....###
.###...###.
..#######..
....###....''', '3': '''
...#####...
.#########.
.###...###.
###.....###
##.......##
.........##
........###
....#####..
....#####..
.......###.
........###
##.......##
##.......##
###.....###
.###...###.
.#########.
...#####...''', 'S': '''
...######....
.##########..
###......##..
##........##.
##........##.
###..........
.#####.......
..#######....
.....######..
........####.
..........###
...........##
##.........##
##........###
####.....###.
.##########..
...######....''', 's': '''
..######..
.########.
###....##.
##........
####......
.#######..
...######.
......####
........##
###....###
.########.
..######..''', 'a': '''
...####....
.########..
.##....##..
........##.
.......###.
...#######.
.######.##.
###.....##.
##......##.
###...####.
.##########
..#####.###''', 'æ': '''
...####....####...
.########.#######.
.##....####....###
........##......##
.......###......##
...###############
.#################
###.....##........
##......##........
###....####....###
.########.#######.
..#####....####...''', 'k': '''
##........
##........
##........
##........
##........
##.....###
##....###.
##...###..
##..###...
##.###....
#####.....
#####.....
##.###....
##..###...
##...###..
##....###.
##.....###''', 'K': '''
##........###
##.......###.
##......###..
##.....###...
##....###....
##...###.....
##..###......
##.###.......
#####........
##.###.......
##..###......
##...###.....
##....###....
##.....###...
##......###..
##.......###.
##........###'''}
SUBTITLE_DRAWINGS = {'4': '''
........###..
.......####..
......#####..
.....##.###..
....##..###..
...##...###..
..##....###..
.##.....###..
##......###..
##......###..
#############
#############
........###..
........###..
........###..
........###..
........###..
........###..''', '2': '''
..######...
##########.
##.....###.
........###
........###
........###
........###
.......###.
......####.
.....####..
....####...
...###.....
..###......
.###.......
###........
###........
###########
###########''', '!': '''
###
###
###
###
###
###
###
###
###
###
.#.
.#.
.#.
...
...
###
###
###''', '5': '''
.#########
.#########
.##.......
.##.......
.##.......
.##.......
.##.......
.######...
.########.
.....####.
.......###
.......###
.......###
.......###
.......###
##....###.
#########.
..#####...''', '-': '''
..............
##############
##############''', '1': '''
....##
######
######
...###
...###
...###
...###
...###
...###
...###
...###
...###
...###
...###
...###
...###
...###
...###''', 'k': '''
###.........
###.........
###.........
###.........
###.........
###.....###.
###....###..
###...###...
###..###....
###.###.....
######......
######......
#######.....
###.####....
###..####...
###...####..
###....####.
###.....####''', 'K': '''
###.......###..
###......###...
###.....###....
###....###.....
###...###......
###..###.......
###.###........
######.........
######.........
#######........
###.####.......
###..####......
###...####.....
###....####....
###.....####...
###......####..
###.......####.
###........####'''}
TITLE_DRAWINGS = {'G': '''
......#########.
....############
...#############
..######......##
.#####..........
.#####..........
#####...........
#####....#######
#####....#######
#####.......####
#####.......####
.#####......####
.#####......####
..######....####
...#############
....############
......#########.''', 'e': '''
....#####....
..#########..
.###########.
.####...####.
#####...#####
#############
#############
#############
#####........
.#####....##.
.###########.
..#########..
....#####....''', 'c': '''
....#######.
..##########
.###########
.#####.....#
#####.......
####........
####........
####........
#####.......
.#####.....#
.###########
..##########
....######..''', 't': '''
....###..
...####..
..#####..
#########
#########
#########
..#####..
..#####..
..#####..
..#####..
..#####..
..#####..
..#####..
..#######
...######
....#####''', 's': '''
..########..
.##########.
##########..
#####.......
#####.......
########....
..########..
....########
.......#####
.......#####
.###########
.##########.
.########...''', 'm': '''
#####..####....#####.
############..#######
#####################
#####################
######..######..#####
#####...#####...#####
#####...#####...#####
#####...#####...#####
#####...#####...#####
#####...#####...#####
#####...#####...#####
#####...#####...#####
#####...#####...#####''', '8': '''
....######....
..##########..
.############.
.####....####.
.####....####.
.#####...####.
..##########..
...########...
..##########..
.############.
####...#######
####.....#####
####......####
#####.....####
.############.
..##########..
....######....''', '2': '''
..########...
###########..
############.
##.....######
........#####
........#####
........#####
.......#####.
......#####..
....#####....
...#####.....
.#####.......
#####........
#############
#############
#############
#############''', '-': '''
.............
#############
#############
#############''', '1': '''
..#####
#######
#######
#######
..#####
..#####
..#####
..#####
..#####
..#####
..#####
..#####
..#####
..#####
..#####
..#####
..#####''', 'k': '''
#####.........
#####.........
#####.........
#####.........
#####.........
#####....####.
#####...####..
#####..####...
#####.####....
#########.....
########......
########......
#########.....
##########....
#####.#####...
#####..#####..
#####...#####.
#####....#####''', 'K': '''
#####......####.
#####.....####..
#####....####...
#####...####....
#####..####.....
#####.####......
#########.......
########........
########........
#########.......
##########......
#####.#####.....
#####..#####....
#####...#####...
#####....#####..
#####.....#####.
#####......#####'''}

# Digits that are moved a pixel, as the gaps between them were uneven, also in the original.
SUBTITLE_NUDGES = {'3': -1, '5': -1, '7': -1}
TITLE_NUDGES = {'5': -1, '7': -1, '8': -1}

# Letters that X.org's Helvetica has in another, smaller shape, and one with the same accent in the right place.
MISSHAPEN = {'\u0160': '\u010c', '\u0161': '\u010d', '\u017d': '\u010c', '\u0178': '\u00c4'}
UNUSABLE = '\u1e66\u1e67'  # the same, but nothing else has their accents

# A font is a dictionary here: for the number of each letter in Unicode, how far it is to the next
# one, and the places (x, y) of its pixels. Row 0 is the one right below the line it stands on.


def set_pixels(rows, left, bottom):
    """The places of the bits in the rows of a bitmap, each a number of bytes."""
    return {(left + x, y - bottom - len(rows)) for y, row in enumerate(rows)
            for x in range(8 * len(row)) if row[x // 8] >> (7 - x % 8) & 1}


def read_wine(height):
    """One size of FontForge's format, which keeps letters as packed bitmaps."""
    source = (TARGET / WINE).read_text('latin-1')
    found = re.finditer(r'^StartChar: .*\nEncoding: -?\d+ (-?\d+) (\d+)', source, re.M)
    unicode = {int(match[2]): int(match[1]) for match in found}
    sizes = re.split(r'^BitmapFont: ', source, flags=re.M)[1:]
    size = next(size for size in sizes if int(size.split()[0]) == height)
    pattern = (r'^BDFChar: (-?\d+) (-?\d+) (-?\d+) (-?\d+) (-?\d+) (-?\d+) (-?\d+).*\n'
               r'((?:(?!BDFChar|EndBitmap|BDFRef).*\n)*)')
    font = {}
    for match in re.finditer(pattern, size, re.M):
        place, _, advance, left, right, bottom, top = (int(match[i]) for i in range(1, 8))
        if unicode.get(place, -1) < 0:
            continue
        width, packed = (right - left) // 8 + 1, ''.join(match[8].split())
        data = (base64.a85decode(packed) if packed else b'').ljust(width * (top - bottom + 1), b'\0')
        rows = [data[width * i:width * (i + 1)] for i in range(top - bottom + 1)]
        font[unicode[place]] = advance, set_pixels(rows, left, bottom)
    return font


def read_bdf(path):
    font = {}
    for letter in path.read_text('latin-1').split('STARTCHAR ')[1:]:
        number, advance = (int(re.search(rf'^{name} (-?\d+)', letter, re.M)[1]) for name in ('ENCODING', 'DWIDTH'))
        _, _, left, bottom = (int(n) for n in re.search(r'^BBX (.*)', letter, re.M)[1].split())
        rows = letter.split('BITMAP\n')[1].split('ENDCHAR')[0].split()
        if number >= 0:
            font[number] = advance, set_pixels([bytes.fromhex(row) for row in rows], left, bottom)
    return font


def draw(path, size):
    """The letters of a TrueType font that is so many pixels high, without any gray."""
    source = ImageFont.truetype(path, size, layout_engine=ImageFont.Layout.BASIC)

    def draw_letter(number):
        picture = Image.new('1', (4 * size, 4 * size))
        pen = ImageDraw.Draw(picture)
        pen.fontmode = '1'
        pen.text((size, 2 * size), chr(number), font=source, fill=1, anchor='ls')
        return round(source.getlength(chr(number))), {
            (x - size, y - 2 * size) for x in range(4 * size) for y in range(4 * size) if picture.getpixel((x, y))}
    missing = draw_letter(0xFFFFF)
    font = {number: draw_letter(number) for number in LETTERS}
    return {number: letter for number, letter in font.items() if letter != missing}


def read_original(folder, number):
    """One of the original's fonts, for the widths of its letters. Most bytes from 128 to 159 are only boxes there."""
    data = next(path for path in folder.iterdir() if path.name.lower() == f'my{number}.fnt').read_bytes()
    # The places are those of a font for Windows 2: its height, its first and its last letter, and then for each
    # letter how wide it is and where its pixels are.
    height, first, last = struct.unpack_from('<H', data, 0x58)[0], data[0x5F], data[0x60]
    font = {}
    for byte in range(first, last + 1):  # which is the number in Unicode, too
        width, start = struct.unpack_from('<HH', data, 0x76 + 4 * (byte - first))
        rows = [bytes(data[start + column * height + y] for column in range((width + 7) // 8)) for y in range(height)]
        if byte not in range(128, 160):
            font[byte] = width, set_pixels(rows, 0, 0)
    return font


def widen(font):
    """Make upright strokes of one pixel two wide, and leave those that are wide already."""
    def is_stroke(pixels, x, y):
        around = [(x, y - 1), (x, y + 1), (x - 1, y - 1), (x - 1, y + 1), (x + 1, y - 1), (x + 1, y + 1)]
        return not {(x - 1, y), (x + 1, y)} & pixels and any(place in pixels for place in around)
    return {number: (advance, pixels | {(x + 1, y) for x, y in pixels if is_stroke(pixels, x, y)})
            for number, (advance, pixels) in font.items()}


def across(pixels):
    """Where a letter begins and ends."""
    return min(x for x, _ in pixels), max(x for x, _ in pixels)


def place(pixels, width, left):
    """A letter that begins there. It gets more room if else it would touch the next one."""
    start, end = across(pixels)
    left = max(0, left)
    return max(width, left + end - start + 2), {(x - start + left, y) for x, y in pixels}


def widen_edges(font):
    """Give letters that lean over their edges, such as a j, more room: the program cuts them there."""
    result = {}
    for number, (advance, pixels) in font.items():
        start, end = across(pixels) if pixels else (0, 0)
        shift = max(0, -start)
        result[number] = max(advance, end + 1) + shift, {(x + shift, y) for x, y in pixels}
    return result


def round_corners(font, letters, steps=(6, 4, 3, 2, 1, 1, 0)):
    """Let round capitals get wider in these steps, from the top and from the bottom, also with accents."""
    result = dict(font)
    for letter in letters:
        pixels = font[ord(letter)][1]
        top, bottom = (end(y for _, y in pixels) for end in (min, max))
        if letter == 'Q':  # whose tail is below the line that the others stand on
            bottom = max(y for _, y in font[ord('O')][1])
        left, right = across({(x, y) for x, y in pixels if y == top + 8})
        is_open = letter == 'C'  # on the right
        corners = {(x, y) for x, y in pixels for row in (min(y - top, bottom - y),) if row in range(len(steps))
                   if x < left + steps[row] or not is_open and x > right - steps[row]}
        for number, (width, all_pixels) in font.items():
            if unicodedata.normalize('NFD', chr(number))[0] == letter:
                result[number] = width, all_pixels - corners
    return result


def redraw(font, drawings):
    """Put new shapes in the place of some letters, also below and above accents."""
    result, shapes = dict(font), {}
    for letter, drawing in drawings.items():
        old, rows = font[ord(letter)][1], drawing.split()
        start = (sum(across(old)) + 1 - len(rows[0])) // 2  # in the middle of the old one, below its accents
        top = min(y for _, y in old)
        shapes[letter] = {(start + x, top + y) for y, row in enumerate(rows) for x, dot in enumerate(row)
                          if dot == '#'}
    for number, (width, pixels) in font.items():
        plain = unicodedata.normalize('NFD', chr(number))[0]
        for shift in range(-3, 4) if plain in shapes else ():
            old = {(x + shift, y) for x, y in font[ord(plain)][1]}
            if old <= pixels:
                result[number] = width, pixels - old | {(x + shift, y) for x, y in shapes[plain]}
                break
    return result


def close_joints(font, letters):
    """Fill the holes, one pixel wide, between a stem and the thick start of its curve, also below accents."""
    result = dict(font)
    for number, (width, pixels) in font.items():
        if unicodedata.normalize('NFD', chr(number))[0] in letters:
            holes = {(x + 1, y) for x, y in pixels if (x + 1, y) not in pixels and (x + 2, y) in pixels
                     and all({(x + across, y - 1), (x + across, y + 1)} & pixels for across in (0, 1, 2))}
            result[number] = width, pixels | holes
    return result


def give_room(font, letters):
    """Make letters wider, also below accents, by one pixel for each time that they are named. Their new drawings
    begin one pixel further left."""
    result = dict(font)
    for number, (width, pixels) in font.items():
        room = letters.count(unicodedata.normalize('NFD', chr(number))[0])
        if room > 0:
            result[number] = width + room, {(x + 1, y) for x, y in pixels}
    return result


def mend(font, misshapen=MISSHAPEN, unusable=UNUSABLE):
    """Put the misshapen letters together again, from the plain letter and the accent of another one."""
    def plain(letter):
        return font[ord(unicodedata.normalize('NFD', letter)[0])][1]
    result = {number: letter for number, letter in font.items() if chr(number) not in unusable}
    for letter, model in misshapen.items():
        top = min(y for _, y in plain(model))
        shift = (sum(across(plain(letter))) - sum(across(plain(model)))) // 2
        accent = {(x + shift, y) for x, y in font[ord(model)][1] if y < top}
        result[ord(letter)] = font[ord(letter)][0], plain(letter) | accent
    return result


def space(font, original, nudges=MappingProxyType({}), gaps_of_one=None):
    """Give each letter the gaps on its left and right that it has in the original.

    So it keeps its own shape and width, and a text looks as even as there. Digits all have the
    same width, for tables, but the "1" can have gaps of its own where no tables are. `nudges`
    moves some of the digits. Letters with accents are put where the plain ones are. What the
    original does not have keeps the gaps of the font.
    """
    def extent(pixels):
        start, end = across(pixels)
        return end - start + 1
    digit_gap = min(original[digit][0] - extent(original[digit][1]) for digit in DIGITS)
    digit_width = max(extent(font[digit][1]) for digit in DIGITS) + digit_gap
    spaced, accented = {}, {}
    for number, (advance, pixels) in font.items():
        plain = ord(unicodedata.normalize('NFD', chr(number))[0])
        width, known = original.get(number, (0, ()))
        if plain != number and plain in font and pixels:
            accented[number] = plain
        elif not known or not pixels:
            spaced[number] = place(pixels, advance, across(pixels)[0]) if pixels else (width or advance, pixels)
        elif gaps_of_one and number == ord('1'):
            left, right = gaps_of_one
            start = across(pixels)[0]
            spaced[number] = left + extent(pixels) + right, {(x - start + left, y) for x, y in pixels}
        elif number in DIGITS:
            (start, end), left = across(pixels), across(known)[0]
            left = min(left, digit_width - (end - start + 1)) + nudges.get(chr(number), 0)
            spaced[number] = digit_width, {(x - start + left, y) for x, y in pixels}
        else:
            (left, right), (start, end) = across(known), across(pixels)
            spaced[number] = left + end - start + width - right, {(x - start + left, y) for x, y in pixels}
    for number, plain in accented.items():
        moved = across(spaced[plain][1])[0] - across(font[plain][1])[0]
        pixels = font[number][1]
        spaced[number] = place(pixels, spaced[plain][0], across(pixels)[0] + moved)
    return spaced


def find_spare_rows(pixels, count, highest):
    """The rows whose loss shows least in a letter: where its strokes go straight up."""
    def cost(row):
        """High where a stroke is only two or three rows thick, as horizontal ones are."""
        total = 0
        for x in (x for x, y in pixels if y == -row):
            above = next(n for n in range(1, 40) if (x, -row - n) not in pixels)
            below = next(n for n in range(1, 40) if (x, -row + n) not in pixels)
            total += {1: 6, 2: 4, 3: 1}.get(above + below - 1, 0)
        return total

    def judge(rows):
        """Two rows should be apart, one in each half."""
        is_near = len(rows) == 2 and rows[1] - rows[0] < 4
        return sum(cost(row) for row in rows) + (3 if is_near else 0), abs(2 * sum(rows) / count - highest - 2)
    return min(combinations(range(2, highest), count), key=judge)


def flatten(font, height, small_height):
    """Take rows out of the letters until capitals have a height. Accents come down with their letters."""
    result = {}
    for number, (advance, pixels) in font.items():
        letter = unicodedata.normalize('NFD', chr(number))[0]
        shape = font.get(ord(letter), (advance, pixels))[1]
        top = max((-y for _, y in shape), default=0)
        is_digit = number in DIGITS
        count = (top if is_digit else max(-y for _, y in font[ord('H')][1])) - height
        rows = find_spare_rows(shape, count, top if letter.isupper() or is_digit else small_height)
        result[number] = advance, {(x, y + sum(-y > row for row in rows)) for x, y in pixels if -y not in rows}
    return result


def write(name, font, source):
    """Write a font as BDF, a plain text."""
    everything = [place for _, pixels in font.values() for place in pixels]
    rise, fall = -min(y for _, y in everything), max(y for _, y in everything) + 1
    lines = ['STARTFONT 2.1', f'COMMENT Made by tools/assets/make_fonts.py out of {Path(source).name}.', 'COMMENT']
    lines += [f'COMMENT {line}'.rstrip() for line in NOTICES[source].splitlines()]
    lines += [f'FONT champytoo-{name}', f'SIZE {rise + fall} 75 75',
              f'FONTBOUNDINGBOX {max(advance for advance, _ in font.values())} {rise + fall} 0 {-fall}',
              'STARTPROPERTIES 2', f'FONT_ASCENT {rise}', f'FONT_DESCENT {fall}', 'ENDPROPERTIES',
              f'CHARS {len(font)}']
    for number, (advance, pixels) in sorted(font.items()):
        left, right = across(pixels) if pixels else (0, 0)
        top, bottom = (min(y for _, y in pixels), max(y for _, y in pixels)) if pixels else (-1, -1)
        size = (right - left + 8) // 8
        rows = [sum(1 << 8 * size - 1 - x + left for x, at in pixels if at == y) for y in range(top, bottom + 1)]
        lines += [f'STARTCHAR U+{number:04X}', f'ENCODING {number}', f'DWIDTH {advance} 0',
                  f'BBX {right - left + 1} {bottom - top + 1} {left} {-1 - bottom}', 'BITMAP',
                  *(f'{row:0{2 * size}X}' for row in rows), 'ENDCHAR']
    (TARGET / f'{name}.bdf').write_text('\n'.join(lines + ['ENDFONT', '']))
    print(f'{name}.bdf: {len(font)} letters, {rise} rows above the line and {fall} below')


def write_both(name, font, source, others, other_source=LIBERATION):
    """Write a font, and the letters that it lacks as another, as they have another license."""
    write(name, font, source)
    write(f'{name}-more', {number: others[number] for number in others.keys() - font.keys()}, other_source)


def main():
    sources, original = Path(sys.argv[1]), Path(sys.argv[2])
    for name, height, size, wider, drawings in (('tiny', 13, 12, '&&', TINY_DRAWINGS),
                                                ('small', 16, 14, 'rt', SMALL_DRAWINGS),
                                                ('medium', 20, 16, 'r', MEDIUM_DRAWINGS)):
        font = redraw(give_room(read_wine(height), wider), drawings)
        if name == 'tiny':
            font = mend(give_room(font, 'y'), {'\u00ff': '\u00fc'}, '')
        write_both(name, font, WINE, widen_edges(draw(sources / LIBERATION, size)))
    letters = read_original(original, 4)
    large = mend(redraw(read_bdf(TARGET / HELVETICA), LARGE_DRAWINGS))
    write_both('large', space(large, letters), HELVETICA,
               space(widen(draw(sources / LIBERATION, 19)), letters))
    larger = flatten(mend(read_bdf(TARGET / LARGER_HELVETICA)), height=17, small_height=14)
    larger = redraw(larger, LARGER_DRAWINGS)
    write_both('larger', space(larger, read_original(original, 5)), LARGER_HELVETICA,
               widen_edges(draw(sources / LIBERATION, 24)))
    subtitle = redraw(read_bdf(TARGET / LUCIDA), SUBTITLE_DRAWINGS)
    write_both('subtitle', space(subtitle, read_original(original, 6), SUBTITLE_NUDGES, (3, 4)), LUCIDA,
               widen_edges(draw(sources / NOTO, 24)), NOTO)
    title = redraw(round_corners(read_bdf(TARGET / BOLD_LUCIDA), 'COQ'), TITLE_DRAWINGS)
    title = close_joints(title, 'bdghmnpqu')
    write_both('title', space(title, read_original(original, 7), TITLE_NUDGES, (3, 3)), BOLD_LUCIDA,
               widen_edges(draw(sources / DEJAVU, 23)), DEJAVU)


if __name__ == '__main__':
    main()
