#!/usr/bin/env python3
"""Writes lib/src/radicals.dart: CJK radicals and the characters they look like.

  python3 tool/make_radical_table.py

From EquivalentUnifiedIdeograph.txt of the Unicode Character Database
(downloaded; the SHA-256 below must match). Run `dart format .` after.
"""

import hashlib
import pathlib
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
URL = "https://www.unicode.org/Public/16.0.0/ucd/EquivalentUnifiedIdeograph.txt"
SHA256 = "628929adae97427348337003e39d29da7b55acdddfac21e06d3dacad92237834"

data = urllib.request.urlopen(URL, timeout=60).read()
found = hashlib.sha256(data).hexdigest()
if found != SHA256:
    raise SystemExit(f"{URL} changed: {found}")

# Japanese fonts draw these radicals like the characters Japan uses.
JAPANESE = {"戶": "戸", "靑": "青", "黑": "黒", "黃": "黄"}

pairs = []
for line in data.decode("utf-8").splitlines():
    line = line.split("#")[0].strip()
    if not line:
        continue
    span, target = (p.strip() for p in line.split(";"))
    target = f"{ord(JAPANESE.get(chr(int(target, 16)), chr(int(target, 16)))):X}"
    first, _, last = span.partition("..")
    for c in range(int(first, 16), int(last or first, 16) + 1):
        # Radicals only, not the strokes (U+31C0 and later).
        if 0x2E80 <= c <= 0x2FD5 and int(target, 16) <= 0xFFFF:
            pairs.append((c, int(target, 16)))

rows = [pairs[i : i + 32] for i in range(0, len(pairs), 32)]
text = lambda k: "\n".join(
    "    '" + "".join(chr(p[k]) for p in r) + "'" for r in rows
)
(ROOT / "lib/src/radicals.dart").write_text(
    f"""// Made by tool/make_radical_table.py: do not edit.
//
// From EquivalentUnifiedIdeograph-16.0.0.txt, Unicode Character Database.
// Copyright © 1991-2024 Unicode, Inc. Unicode License v3
// (https://www.unicode.org/license.txt).

const _radicals =
{text(0)};

const _characters =
{text(1)};

/// Characters for radicals (⾼ U+2FBC, ⻑ U+2ED1) and the ordinary ones they
/// look like (高, 長). Many PDFs name the radical, and then nobody finds the
/// word.
final Map<int, int> radicals = {{
  for (var i = 0; i < _radicals.length; i++)
    _radicals.codeUnitAt(i): _characters.codeUnitAt(i),
}};
""",
    encoding="utf-8",
)
print(len(pairs), "radicals")
