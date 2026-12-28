#!/usr/bin/env python3
"""Make the fonts of 13, 16 and 20 pixels in assets/fonts out of Wine's ms_sans_serif.sfd.

    python3 tools/convert_fonts.py

The source is a font of FontForge, which keeps letters as packed bitmaps. The result is the same
letters in the plain format BDF, which the app reads, and which X.org's fonts have already.
"""
import base64
import re
from pathlib import Path

FOLDER = Path(__file__).parent.parent / 'assets' / 'fonts'
SOURCE = 'ms_sans_serif.sfd'
NAMES = {13: 'tiny', 16: 'small', 20: 'medium'}  # by their height
NOTICE = '''COMMENT Made by tools/convert_fonts.py out of ms_sans_serif.sfd of the Wine project.
COMMENT
COMMENT Copyright (C) 2004 Huw D M Davies, Dmitry Timoshkov
COMMENT Copyright (c) 1993-2026 the Wine project authors
COMMENT
COMMENT This font is free software; you can redistribute it and/or modify it under the terms of
COMMENT the GNU Lesser General Public License as published by the Free Software Foundation;
COMMENT either version 2.1 of the License, or (at your option) any later version. It comes
COMMENT without any warranty. See LGPL-2.1.txt.'''


def unpack(text):
    """The bytes of a bitmap, of which the last group can be short."""
    text = ''.join(text.split())
    return base64.a85decode(text) if text else b''


def read_unicode(source):
    """The Unicode number of each letter by its place in the file."""
    found = re.finditer(r'^StartChar: .*\nEncoding: -?\d+ (-?\d+) (\d+)', source, re.M)
    return {int(match[2]): int(match[1]) for match in found}


def read_letters(size, unicode):
    """Those of one size: the number, how far to the next letter, its box, and its rows."""
    pattern = (r'^BDFChar: (-?\d+) (-?\d+) (-?\d+) (-?\d+) (-?\d+) (-?\d+) (-?\d+).*\n'
               r'((?:(?!BDFChar|EndBitmap|BDFRef).*\n)*)')
    for match in re.finditer(pattern, size, re.M):
        place, _, advance, left, right, bottom, top = (int(match[i]) for i in range(1, 8))
        row = (right - left) // 8 + 1
        pixels = unpack(match[8]).ljust(row * (top - bottom + 1), b'\0')
        rows = [pixels[row * i:row * (i + 1)] for i in range(top - bottom + 1)]
        if unicode.get(place, -1) >= 0:
            yield unicode[place], advance, (right - left + 1, len(rows), left, bottom), rows


def describe(height, ascent, letters):
    """The whole file in BDF."""
    lines = ['STARTFONT 2.1', NOTICE, f'FONT ms-sans-serif-{height}', f'SIZE {height} 96 96',
             f'FONTBOUNDINGBOX {max(letter[2][0] for letter in letters)} {height} 0 {ascent - height}',
             'STARTPROPERTIES 2', f'FONT_ASCENT {ascent}', f'FONT_DESCENT {height - ascent}',
             'ENDPROPERTIES', f'CHARS {len(letters)}']
    for number, advance, box, rows in letters:
        lines += [f'STARTCHAR uni{number:04X}', f'ENCODING {number}', f'SWIDTH {advance * 1000 // height} 0',
                  f'DWIDTH {advance} 0', 'BBX {} {} {} {}'.format(*box), 'BITMAP',
                  *(row.hex().upper() for row in rows), 'ENDCHAR']
    return '\n'.join(lines + ['ENDFONT', ''])


def main():
    source = (FOLDER / SOURCE).read_text('latin-1')
    unicode = read_unicode(source)
    for size in re.split(r'^BitmapFont: ', source, flags=re.M)[1:]:
        height, _, ascent = (int(number) for number in size.split()[:3])
        if height in NAMES:
            letters = sorted(read_letters(size, unicode))
            (FOLDER / f'{NAMES[height]}.bdf').write_text(describe(height, ascent, letters))
            print(f'{NAMES[height]}.bdf: {len(letters)} letters')


if __name__ == '__main__':
    main()
