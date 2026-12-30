#!/usr/bin/env python3
"""Print what `docs/CHANGES.md` says about a version, for its release on GitHub.

    python3 tools/packages/notes.py VERSION

GitHub shows each end of a line in the text of a release, so every paragraph becomes one line here. A
link to another document of the repository needs its whole address there.
"""

import re
import sys
from pathlib import Path

version = sys.argv[1]
changes = (Path(__file__).parents[2] / "docs" / "CHANGES.md").read_text(encoding="utf-8")
found = re.search(rf"^## {re.escape(version)}\n(.*?)(?=^## |\Z)", changes, re.MULTILINE | re.DOTALL)
if not found:
    sys.exit(f"docs/CHANGES.md says nothing about {version}")
text = re.sub(r"(?<=\S)\n *(?=[^\s#|-])", " ", found[1].strip())
documents = f"https://github.com/champytoo/champytoo/blob/v{version}/docs/"
print(re.sub(r"\]\((?!https?:)", f"]({documents}", text))
