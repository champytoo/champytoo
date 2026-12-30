#!/usr/bin/env python3
"""Draw the icon of ChampyToo: a football, in the large pixels of old games.

    python3 -m pip install pillow==13.0.0
    python3 tools/assets/make_icon.py assets/icon

It writes `champytoo.png` for Linux and the window, `champytoo.ico` for Windows, `champytoo.icns` for
Macs, and `football.png` for a line of text in a document. Android gets `champytoo.png` too, and
`tools/packages/android/icon.xml` says what is behind the ball there.
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw

# How bright each pixel is, and nothing where there is a dot.
BALL = """
............dkkkkkkk............
.........aaaaackkkkkkdc.........
.......aaasWWWsaWWWWWaccc.......
......aasWWWWWcWWWWWWWsaac......
.....caWWWWWWaaWWWWWWWWaaac.....
....daWWWWWWWcsWWWWWWWWWasac....
...kcWWWWWWscdWWWWWWWWWWscsac...
..kkasWWWsckkkcWWWWWWWWWskkccc..
..kaaaaackkkkkkcWWWWWWWWakkkdc..
.kcWWWsdkkkkkkkkaWsssssWkkkkkkd.
.ksWWWWakkkkkkkkkccccccdkkkkkkc.
.cWWWWWakkkkkkkkdWWWWssskkkkkkd.
daWWWWWskkkkkkkksWWWWWWsakkkkkdc
csWWWWWskkkkkkkcWWWWWWWssdkkkkdc
csWWWWWskkkkkkkWWWWWWWsssakkkkdc
csWWWWWaaaacdkcWWWWWWssssskkkkdc
csWWWWaaWWWWWscsWWWWsssssacaaacc
csWWWscWWWWWWWaaWWWsssssscasaacc
caWWWcsWWWWWWWscsWssssssacsaaacd
cddaaaWWWWWWWWWaassssssscaaaaacd
.dkkkaWWWWWWWWWscssssssacsaaaac.
.dkkkcWWWWWWssssacaaaaadaaaaaad.
.dkkkkssssssssssckkkkkkcaaaaack.
..kkkkcssssssssskkkkkkkdaaaaad..
..dkkkkasssssssdkkkkkkkdaaaack..
...kkkkkcaasssckkkkkkkkkaaack...
....dkkasaaccckkkkkkkkkkcddd....
.....ddassssssadkkkkkkdaacc.....
......dcaaaaaaaadkkkdaaacc......
.......dccaaaaaaacdaaaccc.......
.........ccccaaaadccccc.........
............ddddddcc............
""".split()
BRIGHTNESS = {"W": 255, "s": 202, "a": 149, "c": 101, "d": 72, "k": 0}
WIDTH = len(BALL)

GRASS = ((22, 112, 30), (12, 90, 20))  # A pitch has light and dark stripes, as it is mown up and down.
STRIPE = 7  # pixels of the ball


def draw_ball(scale):
    ball = Image.new("RGBA", (WIDTH, WIDTH))
    for y, row in enumerate(BALL):
        for x, pixel in enumerate(row):
            if pixel != ".":
                ball.putpixel((x, y), (BRIGHTNESS[pixel],) * 3 + (255,))
    return ball.resize((WIDTH * scale, WIDTH * scale), Image.Resampling.NEAREST)


def draw_pitch(width, scale):
    """The middle of the ball is on the middle of a light stripe."""
    light, dark = GRASS
    pitch = Image.new("RGBA", (width, width), dark)
    stripe = STRIPE * scale
    for start in range((width - stripe) // 2 % (2 * stripe) - 2 * stripe, width, 2 * stripe):
        pitch.paste(light, (start, 0, start + stripe, width))
    return pitch


def rounded_for_macs():
    """Icons of Macs have round corners and some room around them."""
    whole, inner, corner = 1024, 824, 185
    shape = Image.new("L", (whole * 2, whole * 2))
    start = whole - inner
    ImageDraw.Draw(shape).rounded_rectangle((start, start, start + 2 * inner - 1, start + 2 * inner - 1),
                                            corner * 2, fill=255)
    result, ball = draw_pitch(whole, 18), draw_ball(18)
    result.alpha_composite(ball, ((whole - ball.width) // 2,) * 2)
    result.putalpha(shape.resize((whole, whole), Image.Resampling.LANCZOS))
    return result


def main():
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    draw_ball(8).save(folder / "football.png", optimize=True)
    draw_ball(16).save(folder / "champytoo.png", optimize=True)
    windows = [draw_ball(24).resize((size, size), Image.Resampling.BOX) for size in (256, 64, 48, 32, 24, 16)]
    windows[0].save(folder / "champytoo.ico", sizes=[picture.size for picture in windows],
                    append_images=windows[1:])
    rounded_for_macs().save(folder / "champytoo.icns")


main()
