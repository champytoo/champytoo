#!/usr/bin/env python3
"""Boot the original, open New Game, pick the English league: the screens must offer the known controls.

    python3 tools/oracle/smoke.py        # about a second; pictures in work/oracle/smoke-*.png
"""
import tempfile
from pathlib import Path

from play import Game
from machine import ROOT

STEPS = [('front', None, [0, 4, 5, 6, 7, 99]),            # New, Restore, Delete, Directory, Fame, Quit
         ('leagues', 0, [*range(9), 99]),                 # nine leagues, Done
         ('chosen', 0, [*range(9), 99]),
         ('slots', 99, [*range(1, 8), 99])]               # seven save slots, Cancel


def main():
    with tempfile.TemporaryDirectory() as disk:
        game = Game(writes=disk)
        for name, press, expected in STEPS:
            game.start() if press is None else game.press(press)
            found = [h[0] for h in game.hotspots()]
            game.shot(ROOT / f'work/oracle/smoke-{name}.png')
            assert found == expected, f'{name}: controls {found}, expected {expected}'
        state = Path(disk) / 'slots.state'
        game.save_state(state)
        game.press(99)
        with tempfile.TemporaryDirectory() as other:
            fresh = Game(writes=other)               # a machine that has not booted
            fresh.load_state(state)
            fresh.press(99)
            assert fresh.hotspots() == game.hotspots(), 'the restored run offers other controls'
            assert fresh.picture() == game.picture(), 'the restored run draws another picture'
    print('ok:', ', '.join(name for name, _, _ in STEPS), 'and snapshot/restore')


main()
