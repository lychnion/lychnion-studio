# Lychnion Studio

Tools for publishers: turn your own web pages into a guide for
[Lychnion](https://github.com/lychnion/lychnion), the offline safety app.
People can then read your guide and ask about it on their phones, even
without internet.

```bash
dart pub get
dart run bin/lychnion_studio.dart draft --id jp.city.example.bousai --publisher "Example City" https://www.city.example.lg.jp/bousai/jishin.html
dart run bin/lychnion_studio.dart build draft.json
dart run bin/lychnion_studio.dart check build/jp.city.example.bousai.sqlite
```

- `draft` reads your pages (addresses, or saved `.html`, `.txt` and
  `.pdf` files) and writes `draft.json`: the guide's name, notice, sources and
  passages. Review and edit it. Pages can be in UTF-8, Shift_JIS or
  EUC-JP. PDFs need real text: scans are refused, there is no OCR.
  Short passages it leaves out, and what your own rules for your site
  drop, are listed in the draft too.
- `build` writes `build/<id>.sqlite` in the format the app reads, and
  checks it.
- `check` opens a guide file as the app does.

You then sign and publish the file with the Lychnion desktop app
("Publish your own"). The whole process, what makes a good guide and how
to keep your key: [docs/publishing.md](docs/publishing.md), in Japanese
[docs/publishing.ja.md](docs/publishing.ja.md). Change both together; a
test compares their headings, steps, commands and links.

The guide format is the one Lychnion's own guides use (built by
`tool/build_package.py` in lychnion-data). The tables, writing a guide
and the check come from `lychnion_guide` in
[lychnion/lychnion](https://github.com/lychnion/lychnion/tree/main/packages/lychnion_guide),
the package the app uses, so a guide that passes `check` here passes in
the app. `pubspec.yaml` pins it to a commit (`ref`); to move it, set a
newer commit on the app's `main` (never a PR branch: it may disappear)
and run `dart pub upgrade lychnion_guide`. Pure Dart, no
Flutter.

Not yet: text in pictures (scanned PDFs), translation, a desktop window,
heading levels (the guide format has one heading for each passage).

PDFs are untrusted input. `lib/src/pdf.dart` reads them in an isolate of
its own with limits for pages (300), unpacked size (64 MB for one part,
256 MB in all), memory (1 GB) and time (60 s). The limits for unpacked
size are a first look that a tricky file can get around (packed twice, for
example); then the limits for memory and time stop it. The file format is read by
[`pdf_cos`](https://pub.dev/packages/pdf_cos) (Apache-2.0, pure Dart),
pinned to an exact version; fonts, page layout and tables are read here.
A character the PDF does not name becomes `�`, never a guess.

Web pages are untrusted input too: each is read in an isolate of its own
that is stopped after 30 s, or when the program's memory grows by more than
1 GB, because the `html` package can need far more of both than the size of
a page suggests (`lib/src/limited.dart`).

The Shift_JIS and EUC-JP tables (`lib/src/jis_index.dart`) are made from
the [WHATWG Encoding Standard](https://encoding.spec.whatwg.org/)
(BSD 3-Clause, notice in the file) by `python3 tool/make_jis_tables.py`,
which also writes the test fixtures. The table of kanji radicals
(`lib/src/radicals.dart`) is made from the
[Unicode Character Database](https://www.unicode.org/ucd/) (Unicode
License, notice in the file) by `python3 tool/make_radical_table.py`.

## Licence

AGPL-3.0, see [LICENSE](LICENSE).
