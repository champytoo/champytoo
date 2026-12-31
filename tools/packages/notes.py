#!/usr/bin/env python3
"""Print the text for a release on GitHub: what `CHANGES.md` says about the version, and how to install it.

    python3 tools/packages/notes.py VERSION

GitHub shows each end of a line in the text of a release, so every paragraph becomes one line here. A
link to another document of the repository needs its whole address there.
"""

import re
import sys
from pathlib import Path

INSTALLATION = """
## Installation

Your saved games stay when you replace an older version.

- **Mac** (macOS 11 or later): the `.dmg`. Open it and drag ChampyToo to your applications. Your Mac does not know who
  made it, and refuses to open it the first time. Then open System Settings, Privacy & Security, scroll down, and press
  "Open Anyway".
- **Windows** (10 or later): the `.zip`. Unpack it and start `ChampyToo.exe`. If Windows warns you, press "More info"
  and "Run anyway".
- **Steam Deck**: the `.AppImage` with `x86_64` in its name. In Desktop Mode, right-click it, open its properties, and
  tick the box that lets it run as a program. Then right-click it again and choose "Add to Steam". From then on it is in
  your library as a non-Steam game, also in Gaming Mode.
- **Linux**: the `.AppImage`, with `x86_64` in its name for most computers and `aarch64` for those with an ARM
  processor. Before you start it the first time, right-click it, open its properties, and tick the box that lets it run
  as a program. `chmod +x` does the same.
- **Android** (8 or later): the `.apk`. Open it on the device. Android first asks you to allow the app that you open it
  with, such as your browser, to install others.
"""

version = sys.argv[1]
changes = (Path(__file__).parents[2] / "CHANGES.md").read_text(encoding="utf-8")
heading = rf"^## {re.escape(version)} \(\d{{4}}-\d\d-\d\d\)\n"
found = re.search(heading + r"(.*?)(?=^## |\Z)", changes, re.MULTILINE | re.DOTALL)
if not found:
    sys.exit(f"CHANGES.md has no part about {version}, with its date in the heading: ## {version} (YYYY-MM-DD)")
text = re.sub(r"(?<=\S)\n *(?=[^\s#|-])", " ", found[1].strip() + "\n" + INSTALLATION.rstrip())
documents = f"https://github.com/champytoo/champytoo/blob/v{version}/"
print(re.sub(r"\]\((?!https?:)", f"]({documents}", text))
