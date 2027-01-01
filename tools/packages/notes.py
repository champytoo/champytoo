#!/usr/bin/env python3
"""Print the text for a release on GitHub: what `CHANGES.md` says about the version, and how to install it.

    python3 tools/packages/notes.py VERSION

GitHub shows each end of a line in the text of a release, so every paragraph becomes one line here. A
link to another document of the repository needs its whole address there.
"""

import re
import sys
from pathlib import Path

# Each platform is folded up, so that people also see what comes below them.
INSTALLATION = """
## Installation

Your saved games stay when you replace an older version.

<details>
<summary><b>Mac instructions</b></summary>

Download the `.dmg` (macOS 11 or later), open it, and drag ChampyToo to your applications. Your Mac does not know who
made it, and refuses to open it the first time. Then open System Settings, Privacy & Security, scroll down, and press
"Open Anyway".

</details>

<details>
<summary><b>Windows instructions</b></summary>

Download the `.zip` (Windows 10 or later), unpack it, and start `ChampyToo.exe`. If Windows warns you, press "More info"
and "Run anyway".

</details>

<details>
<summary><b>Steam Deck instructions</b></summary>

Download the `.AppImage` with `x86_64` in its name. In Desktop Mode, right-click it, open its properties, and tick the
box that lets it run as a program. Then right-click it again and choose "Add to Steam". From then on it is in your
library as a non-Steam game, also in Gaming Mode.

</details>

<details>
<summary><b>Linux instructions</b></summary>

Download the `.AppImage`, with `x86_64` in its name for most computers and `aarch64` for those with an ARM processor.
Before you start it the first time, right-click it, open its properties, and tick the box that lets it run as a
program. `chmod +x` does the same.

</details>

<details>
<summary><b>Android instructions</b></summary>

Download the `.apk` (Android 8 or later), and open it on the device. Android first asks you to allow the app that you
open it with, such as your browser, to install others.

</details>

When you first start the game, you'll have to import data files from the original game. See
[here](README.md#installation) for details.
"""

version = sys.argv[1]
changes = (Path(__file__).parents[2] / "CHANGES.md").read_text(encoding="utf-8")
heading = rf"^## {re.escape(version)} \(\d{{4}}-\d\d-\d\d\)\n"
found = re.search(heading + r"(.*?)(?=^## |\Z)", changes, re.MULTILINE | re.DOTALL)
if not found:
    sys.exit(f"CHANGES.md has no part about {version}, with its date in the heading: ## {version} (YYYY-MM-DD)")
text = re.sub(r"(?<=\S)\n *(?=[^\s#|<-])", " ", "## Changes\n\n" + found[1].strip() + "\n" + INSTALLATION.rstrip())
documents = f"https://github.com/champytoo/champytoo/blob/v{version}/"
print(re.sub(r"\]\((?!https?:)", f"]({documents}", text))
