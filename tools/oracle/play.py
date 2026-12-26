"""Drive the original from Python: read its hotspot table, press a hotspot, take a picture.

    game = Game(); game.start(); game.press(5); game.shot('work/a.png')

Every screen registers its clickable areas in one table (listing A0606C, 22 bytes each, 150 at most)
that one routine polls (13CE0), so a screen's controls can be listed without knowing the screen.
"""
import struct

from machine import Machine, Stop

HOTSPOTS, HOTSPOT_SIZE, HOTSPOT_COUNT = 0xA0606C, 22, 150


class Game(Machine):
    quiet = 30                 # polls without a new press that count as "waiting for the player"

    def __init__(self, *a, **k):
        super().__init__(*a, **k)
        self.script, self.polls = [], 0
        self.idle = self._poll

    def _poll(self, _):
        self.polls += 1
        if self.pending or self.interrupted:
            return
        if self.script:
            if self.polls >= 3:
                self.script.pop(0)()
                self.polls = 0
        elif self.polls > self.quiet:
            self.polls = 0
            raise Stop('waiting')

    def _until_waiting(self, run):
        try:
            run()
        except Stop as stop:
            if str(stop) != 'waiting':
                raise

    def start(self):
        self._until_waiting(self.boot)

    def go(self):
        self._until_waiting(self.resume)

    def hotspots(self):
        """[(index, x, y, width, height, the seven remaining words)] of the areas in force."""
        rows = []
        table = self.read(self.at(HOTSPOTS), HOTSPOT_SIZE * HOTSPOT_COUNT)
        for i in range(HOTSPOT_COUNT):
            x, y, width, height, *rest = struct.unpack_from('<11h', table, i * HOTSPOT_SIZE)
            if rest[1]:
                rows.append((i, x, y, width, height, rest))
        return rows

    def click(self, x, y, button=1):
        self.script += [lambda: self.move_mouse(x, y), lambda: self.move_mouse(x, y, button),
                        lambda: self.move_mouse(x, y, 0)]
        self.go()

    def press(self, index, button=1):
        _, x, y, width, height, _ = next(h for h in self.hotspots() if h[0] == index)
        self.click(x + width // 2, y + height // 2, button)

    def type(self, text, enter=True):
        self.keys += [ord(c) for c in text] + ([0x1C0D] if enter else [])
        self.go()

    shot = Machine.save_picture
