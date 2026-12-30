#!/usr/bin/env python3
"""Make a photo for behind the pages like the original's: 640x480, with at most 64 colors, as PCX.

    pip3 install --user pillow
    python3 tools/assets/convert_photo.py PICTURE assets/photos/background.pcx [SIDE [LIGHT]]

A picture that is too wide loses its left side with a SIDE of 1, its right side with 0, and half of
each with 0.5, as usual. LIGHT is how bright the result is, 1 as before. What the file has besides
its pixels, such as where it was taken, is left out.
"""
import struct
import sys

from PIL import Image, ImageEnhance, ImageOps

SIZE = (640, 480)
COLORS = 64
UNUSED = 16  # a place of the palette that the game's photos do not use


def choose_colors(photo):
    """The photo in as many colors as there are places, from the darkest on."""
    few = photo.quantize(COLORS - 1, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    colors = [tuple(few.getpalette()[3 * i:3 * i + 3]) for i in range(COLORS - 1)]
    colors.sort(key=lambda color: 299 * color[0] + 587 * color[1] + 114 * color[2])
    colors.insert(UNUSED, colors[UNUSED])
    model = Image.new('P', (1, 1))
    model.putpalette([part for color in colors for part in color])
    pixels = photo.quantize(palette=model, dither=Image.Dither.FLOYDSTEINBERG).tobytes()
    return colors, pixels.replace(bytes([UNUSED]), bytes([UNUSED + 1]))


def pack(row):
    """Say of equal pixels only how many there are."""
    at = 0
    while at < len(row):
        count = 1
        while at + count < len(row) and count < 63 and row[at + count] == row[at]:
            count += 1
        yield bytes([0xC0 + count, row[at]]) if count > 1 or row[at] >= 0xC0 else row[at:at + 1]
        at += count


def main():
    side, light = [float(text) for text in sys.argv[3:]] + [0.5, 1.0][len(sys.argv) - 3:]
    photo = ImageOps.fit(Image.open(sys.argv[1]).convert('RGB'), SIZE, Image.Resampling.LANCZOS,
                         centering=(side, 0.5))
    photo = ImageEnhance.Brightness(photo).enhance(light)
    colors, pixels = choose_colors(photo)
    width, height = SIZE
    header = struct.pack('<4B6H48sBBHH', 10, 5, 1, 8, 0, 0, width - 1, height - 1, width, height,
                         b'', 0, 1, width, 1).ljust(128, b'\0')
    rows = b''.join(b''.join(pack(pixels[y * width:(y + 1) * width])) for y in range(height))
    palette = bytes(part for color in colors for part in color).ljust(768, b'\0')
    with open(sys.argv[2], 'wb') as file:
        file.write(header + rows + b'\x0C' + palette)


if __name__ == '__main__':
    main()
