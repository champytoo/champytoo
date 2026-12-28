#!/usr/bin/env python3
"""Make the fonts in assets/fonts/ out of the free ones that they come from.

    python3 -m pip install pillow==13.0.0
    python3 tools/make_fonts.py SOURCES cm9798-official

SOURCES is a folder with the three TrueType fonts that docs/ASSETS.md names. The other two sources
are in assets/fonts/sources/. The second folder is a copy of the original: the letters of 24 and 29
pixels get the widths that they have there, so that names and tables fit the pages. No pixel of the
original's letters is copied.

Another version of Pillow, or of the FreeType within it, can draw some letters a little differently.
"""
import base64
import re
import struct
import sys
import unicodedata
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

TARGET = Path(__file__).parent.parent / 'assets' / 'fonts'
WINE = 'sources/ms_sans_serif.sfd'
HELVETICA = 'sources/helvR14.bdf'
LIBERATION, NOTO, DEJAVU = 'LiberationSans-Regular.ttf', 'NotoSans-Medium.ttf', 'DejaVuSans-Bold.ttf'
WINDOWS = {ord(letter) for letter in bytes(range(32, 256)).decode('cp1252', 'ignore')}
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


def fit(font, original):
    """Give letters the widths that they have in the original, and put them where it has them.

    A letter that is wider than the original's gets more room on its right. If there is any on its
    left, a small letter takes that first.

    Letters with accents that the original does not have are put where the plain ones are. All
    others keep the gaps of the font.
    """
    fitted = {}
    for number, (advance, pixels) in font.items():
        width, known = original.get(number, (0, ()))
        if known:
            (left, right), (start, end) = across(known), across(pixels)
            spare = (right - left) - (end - start)  # if the letter is narrower than the original's
            left += max(0, spare) // 2
            if not chr(number).isupper():  # those begin the names in a list, which has a straight edge
                left = min(left, max(0, width - 2 - (end - start)))
            fitted[number] = place(pixels, width, left)
        elif number in original or not pixels:
            fitted[number] = (width or advance), pixels
    for number in font.keys() - fitted.keys():
        advance, pixels = font[number]
        plain = ord(unicodedata.normalize('NFD', chr(number))[0])
        if plain != number and plain in fitted:
            moved = across(fitted[plain][1])[0] - across(font[plain][1])[0]
            fitted[number] = place(pixels, fitted[plain][0], across(pixels)[0] + moved)
        else:
            fitted[number] = place(pixels, advance, across(pixels)[0])
    return fitted


def write(name, font, source):
    """Write a font as BDF, a plain text."""
    everything = [place for _, pixels in font.values() for place in pixels]
    rise, fall = -min(y for _, y in everything), max(y for _, y in everything) + 1
    lines = ['STARTFONT 2.1', f'COMMENT Made by tools/make_fonts.py out of {Path(source).name}.', 'COMMENT']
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


def write_both(name, font, source, others):
    """Write a font, and the letters that it lacks as another, as they have another license."""
    write(name, font, source)
    write(f'{name}-more', {number: others[number] for number in others.keys() - font.keys()}, LIBERATION)


def main():
    sources, original = Path(sys.argv[1]), Path(sys.argv[2])
    for name, height, size in (('tiny', 13, 12), ('small', 16, 14), ('medium', 20, 16)):
        write_both(name, read_wine(height), WINE, widen_edges(draw(sources / LIBERATION, size)))
    letters = read_original(original, 4)
    write_both('large', fit(read_bdf(TARGET / HELVETICA), letters), HELVETICA,
               fit(widen(draw(sources / LIBERATION, 19)), letters))
    write('larger', fit(draw(sources / LIBERATION, 24), read_original(original, 5)), LIBERATION)
    write('subtitle', widen_edges(draw(sources / NOTO, 25)), NOTO)
    write('title', widen_edges(draw(sources / DEJAVU, 23)), DEJAVU)


if __name__ == '__main__':
    main()
