import 'dart:math' as math;

import 'pdf_page.dart';

// Turns the characters of a page into lines of text. A PDF only says where
// each character is, so this decides what belongs together:
//
// - A table with ruled lines: one line per row, its cells joined with " | ",
//   also when a cell's text wraps. A cell that spans several rows (a
//   district beside its shelters) is repeated in each.
// - Other text: in the order the PDF draws it, which keeps columns apart.
//   Wide gaps become " | ". Lines a paragraph wrapped are joined.

/// Between the cells of a table row.
const cellMark = ' | ';

/// Between the lines of a cell. They can be one wrapped name or two entries:
/// a PDF does not say which.
const lineMark = ' / ';

/// The lines of a page; whether it has columns without ruled lines, for
/// which nobody can tell from the PDF what belongs to one row; whether a
/// character seems to be drawn as a picture; whether a cell has several lines
/// ([lineMark]); and whether a cell's characters were read downwards as one
/// word.
typedef PageLines = ({
  List<String> lines,
  bool looseColumns,
  bool drawn,
  bool stacked,
  bool downwards,
});

/// Lays out [page] as lines of text.
PageLines layOut(PageContent page) {
  final glyphs = _readable(page.glyphs);
  final drawn = _Grid(page.horizontal, page.verticals);
  final drawnCells = [
    for (final g in glyphs) drawn.cellAt(g.centerX, g.centerY),
  ];
  final ruled = _withoutFrames(drawn, glyphs, drawnCells);
  final underlines = _underlines(ruled, glyphs);
  final grid = underlines.isEmpty ? ruled : ruled.without(underlines);
  // Which characters stand in the cells of a table.
  final cells = <_Cell>{};
  final cellOf = <_Cell?>[];
  final byKey = <_Cell, _Cell>{};
  for (final (i, g) in glyphs.indexed) {
    var cell = grid == drawn
        ? drawnCells[i]
        : grid.cellAt(g.centerX, g.centerY);
    if (cell != null) {
      final found = cell;
      cell = byKey.putIfAbsent(found, () => found);
      if (found.stretched) cell.stretched = true;
      if (found.stretched ||
          underlines.isNotEmpty &&
              !found.isAt(ruled.cellAt(g.centerX, g.centerY))) {
        cell.guessed++;
      } else if (ruled != drawn && !found.isAt(drawnCells[i])) {
        cell.framed++;
      }
      cell.glyphs.add(g);
      cells.add(cell);
    }
    cellOf.add(cell);
  }
  final unclear = grid.unclear;
  // The cells whose sides go through words, and how often.
  Map<_Cell, int> cuts() {
    final cut = <_Cell, int>{};
    for (var i = 1; i < glyphs.length; i++) {
      final (a, b) = (cellOf[i - 1], cellOf[i]);
      if (a == b || !_touch(glyphs[i - 1], glyphs[i])) continue;
      for (final c in [?a, ?b]) {
        cut.update(c, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    return cut;
  }

  var cut = cuts();
  // An edge looked for beyond a shorter line is wrong if it cuts a word.
  final wrong = {
    for (final c in cut.keys)
      if (c.stretched) c,
  };
  if (wrong.isNotEmpty) {
    cells.removeAll(wrong);
    for (var i = 0; i < cellOf.length; i++) {
      if (wrong.contains(cellOf[i])) cellOf[i] = null;
    }
    cut = cuts();
  }
  // Lines that go through words are not those of a table, or the tool reads
  // them wrong. Characters found beyond a shorter line or in a small frame do
  // not speak for one.
  bool whole(List<_Cell> t) =>
      t.fold(0, (n, c) => n + (cut[c] ?? 0)) <=
      0.02 * t.fold(0, (n, c) => n + c.glyphs.length - c.guessed - c.framed);
  final all = _tables(cells);
  final tables = [...all.where(whole)];
  final tableOf = {
    for (final t in tables)
      for (final c in t) c: t,
  };

  final out = <String>[];
  final done = <List<_Cell>>{};
  final free = <Glyph>[];
  // Characters with ruled lines around them.
  final framed = {
    for (final (i, g) in glyphs.indexed)
      if (cellOf[i] != null) g,
  };
  final bands = <int, int>{};
  var rowsOnly = false;
  void flush() {
    if (free.isEmpty) return;
    final lines = _freeLines(free);
    for (final l in lines) {
      if (l.columns > 1) {
        bands.update(l.y.round(), (n) => n + 1, ifAbsent: () => 1);
      }
    }
    rowsOnly = rowsOnly || _inRows(lines, ruled);
    out.addAll(_paragraphs(lines, framed, ruled.horizontal));
    free.clear();
  }

  for (final (i, g) in glyphs.indexed) {
    final table = tableOf[cellOf[i]];
    if (table == null) {
      free.add(g);
    } else if (done.add(table)) {
      flush();
      out.addAll(_rows(table));
    }
  }
  flush();
  out.addAll(page.turned);
  return (
    lines: [
      for (final l in out)
        if (l.trim().isNotEmpty) l.trim(),
    ],
    looseColumns:
        bands.length >= 2 ||
        wrong.isNotEmpty ||
        tables.length < all.length ||
        tables.any(_overRows) ||
        unclear && tables.isNotEmpty ||
        _beside(tables, glyphs, tableOf, cellOf) ||
        rowsOnly,
    stacked: tableOf.keys.any((c) => c.lines.length > 1 && !c.downwards),
    downwards: tableOf.keys.any((c) => c.downwards),
    drawn: _drawnCharacter(page, glyphs),
  );
}

/// Whether a character stands beside the cells of one of [tables] but in none
/// of them: it is missing in its row.
bool _beside(
  List<List<_Cell>> tables,
  List<Glyph> glyphs,
  Map<_Cell, List<_Cell>> tableOf,
  List<_Cell?> cellOf,
) {
  final free = [
    for (final (i, g) in glyphs.indexed)
      if (tableOf[cellOf[i]] == null && g.text.trim().isNotEmpty) g,
  ];
  if (free.isEmpty) return false;
  for (final t in tables) {
    // Also as far as the first and the last line of the table both go: a
    // column whose texts stand in no cell can be there. One longer line says
    // nothing.
    final first = t.reduce((a, b) => a.upper >= b.upper ? a : b);
    final last = t.reduce((a, b) => a.lower <= b.lower ? a : b);
    final top = first.grid.horizontal[first.top];
    final bottom = last.grid.horizontal[last.bottom];
    final left = math.min(
      t.map((c) => c.start).reduce(math.min),
      math.max(top.from, bottom.from),
    );
    final right = math.max(
      t.map((c) => c.end).reduce(math.max),
      math.min(top.to, bottom.to),
    );
    // The heights with cells, without overlaps.
    final rows = <(double, double)>[];
    for (final c in [...t]..sort((a, b) => a.lower.compareTo(b.lower))) {
      if (rows.isNotEmpty && c.lower <= rows.last.$2) {
        rows.last = (rows.last.$1, math.max(rows.last.$2, c.upper));
      } else {
        rows.add((c.lower, c.upper));
      }
    }
    if (free.any(
      (g) =>
          g.centerX > left &&
          g.centerX < right &&
          rows.any((r) => g.centerY > r.$1 && g.centerY < r.$2),
    )) {
      return true;
    }
  }
  return false;
}

/// Whether an edge beyond a shorter line or an underline can be wrong, as
/// that line may be the edge: the cell reaches over several rows, or its text
/// stands higher or lower than all text of a cell beside it.
bool _overRows(List<_Cell> table) => table.any(
  (a) =>
      a.guessed > 0 &&
      table.any(
        (b) =>
            b.upper < a.upper + 1 &&
                b.lower > a.lower - 1 &&
                b.upper - b.lower < a.upper - a.lower - 1 ||
            math.min(a.upper, b.upper) - math.max(a.lower, b.lower) > 1 &&
                (a.textLower > b.textUpper || b.textLower > a.textUpper),
      ),
);

/// Whether [lines] have a table that has only lines between its rows: at
/// least three below each other, no upright line that meets them, and texts
/// with a wide gap between them in one row.
bool _inRows(List<_Line> lines, _Grid grid) {
  final rows = <(Rule, Rule), List<_Line>>{};
  for (final l in lines) {
    if (l.vertical) continue;
    final wide = [
      for (final r in grid.horizontal)
        if (r.from < l.left + 1 && r.to > l.right - 1) r,
    ];
    final y = l.glyphs.first.centerY;
    final above = wide.indexWhere((r) => r.at > y);
    if (wide.length < 3 || above < 1) continue;
    final (low, high) = (wide[above - 1], wide[above]);
    if (high.at - y > 6 * l.size || y - low.at > 6 * l.size) continue;
    (rows[(low, high)] ??= []).add(l);
  }
  bool open(Rule r) => !grid.verticals.any(
    (v) =>
        v.from < r.at + 1 &&
        v.to > r.at - 1 &&
        v.at > r.from - 1 &&
        v.at < r.to + 1,
  );
  return rows.entries.any((e) {
    final gap =
        e.value.any((l) => l.columns > 1) ||
        e.value.map((l) => l.left).reduce(math.max) >
            e.value.map((l) => l.right).reduce(math.min) +
                2 * e.value.first.size;
    return gap && open(e.key.$1) && open(e.key.$2);
  });
}

/// The lines of [grid] under or through words: as long as the words, and not
/// meeting an upright line.
Set<Rule> _underlines(_Grid grid, List<Glyph> glyphs) {
  final rows = <int, List<Glyph>>{};
  for (final g in glyphs) {
    if (!g.vertical && g.text.trim().isNotEmpty) {
      (rows[g.y ~/ 10] ??= []).add(g);
    }
  }
  return {
    for (final r in grid.horizontal)
      if (!grid.verticals.any(
        (v) =>
            v.from < r.at + 1 &&
            v.to > r.at - 1 &&
            v.at > r.from - 1 &&
            v.at < r.to + 1,
      ))
        if ([
              for (var k = r.at ~/ 10 - 2; k <= r.at ~/ 10 + 2; k++)
                for (final g in rows[k] ?? const <Glyph>[])
                  if (r.at < g.y + 0.6 * g.size &&
                      r.at > g.y - 0.35 * g.size &&
                      g.centerX > r.from &&
                      g.centerX < r.to)
                    g,
            ]
            case final over when over.isNotEmpty)
          if ((over.map((g) => g.left).reduce(math.min) - r.from).abs() <
                  0.2 * over.first.size &&
              (over.map((g) => g.right).reduce(math.max) - r.to).abs() <
                  0.2 * over.first.size)
            r,
  };
}

/// Whether [b] follows [a] within a word.
bool _touch(Glyph a, Glyph b) =>
    !a.vertical &&
    !b.vertical &&
    a.text.trim().isNotEmpty &&
    b.text.trim().isNotEmpty &&
    (a.y - b.y).abs() < 0.1 * a.size &&
    (b.left - a.right).abs() < 0.1 * a.size;

/// Whether a small drawing of [page] stands in or beside a line of text,
/// as large as its characters: often ① or a rare kanji in a name, drawn
/// because the font did not have it.
bool _drawnCharacter(PageContent page, List<Glyph> glyphs) {
  final lines = <int, List<Glyph>>{};
  for (final g in glyphs) {
    if (!g.vertical && g.text.trim().isNotEmpty) {
      (lines[g.centerY ~/ 10] ??= []).add(g);
    }
  }
  return page.shapes.any((s) {
    final (x, y) = ((s.left + s.right) / 2, (s.bottom + s.top) / 2);
    final (width, height) = (s.right - s.left, s.top - s.bottom);
    var beside = false;
    for (var k = y ~/ 10 - 1; k <= y ~/ 10 + 1; k++) {
      for (final g in lines[k] ?? const <Glyph>[]) {
        if ((g.centerY - y).abs() > 0.35 * g.size) continue;
        if (height < 0.6 * g.size || height > 1.3 * g.size) continue;
        if (width < 0.6 * g.size || width > 1.6 * g.size) continue;
        // Around a character: a mark for it, and it can be read.
        if (x > g.left && x < g.right) return false;
        if ((g.centerX - x).abs() < 2 * g.size) beside = true;
      }
    }
    return beside;
  });
}

/// [glyphs] without the second copy of characters drawn twice (a cheap way
/// to make them bold), and without furigana, which `draft` leaves out of web
/// pages too.
List<Glyph> _readable(List<Glyph> glyphs) {
  final seen = <(int, int), List<Glyph>>{};
  (int, int) place(double x, double y) => (x ~/ 12, y ~/ 12);
  Iterable<Glyph> near(double x, double y) sync* {
    final (cx, cy) = place(x, y);
    for (var i = -2; i <= 2; i++) {
      for (var j = -3; j <= 1; j++) {
        yield* seen[(cx + i, cy + j)] ?? const [];
      }
    }
  }

  final once = <Glyph>[];
  for (final g in glyphs) {
    if (!g.x.isFinite || !g.y.isFinite || !g.size.isFinite) continue;
    if (g.x.abs() > 1e6 || g.y.abs() > 1e6) continue;
    final copy =
        g.text.trim().isNotEmpty &&
        near(g.x, g.y).any(
          (o) =>
              o.text == g.text &&
              o.run != g.run &&
              (o.x - g.x).abs() < 0.2 * g.size &&
              // Narrow digits: the same one twice is no copy.
              (g.vertical ||
                  (o.x - g.x).abs() <= 0.45 * math.min(o.width, g.width)) &&
              (o.y - g.y).abs() < 0.2 * g.size,
        );
    if (copy) continue;
    once.add(g);
    (seen[place(g.x, g.y)] ??= []).add(g);
  }
  return [
    for (final g in once)
      if (g.vertical || !_kana(g.text) || !near(g.x, g.y).any(_reads(g))) g,
  ];
}

/// Whether a character is the kanji that the small kana [g] above it spells.
bool Function(Glyph) _reads(Glyph g) =>
    (o) =>
        !o.vertical &&
        o.size >= 1.7 * g.size &&
        _kanji(o.text) &&
        g.y > o.y + 0.7 * o.size &&
        g.y < o.y + 1.4 * o.size &&
        g.centerX > o.left - 0.5 * g.size &&
        g.centerX < o.right + 0.5 * g.size;

bool _kana(String s) =>
    s.isNotEmpty && s.codeUnits.every((c) => c >= 0x3041 && c <= 0x30ff);

bool _kanji(String s) {
  if (s.isEmpty) return false;
  final c = s.runes.first;
  return c >= 0x3400 && c <= 0x9fff ||
      c >= 0xf900 && c <= 0xfaff ||
      c == 0x3005;
}

/// Written without spaces between words: kana, kanji, and their
/// punctuation and wide letters.
bool _wide(String s, {bool last = false}) {
  if (s.isEmpty) return false;
  final c = last ? s.runes.last : s.runes.first;
  return c >= 0x2e80 && c <= 0xa4cf ||
      c >= 0xf900 && c <= 0xfaff ||
      c >= 0xfe30 && c <= 0xfe4f ||
      c >= 0xff00 && c <= 0xffef ||
      c >= 0x20000 && c <= 0x3ffff;
}

/// [a] and [b] as one text: a space only between words that need one.
String _join(String a, String b) {
  final (l, r) = (a.trimRight(), b.trimLeft());
  if (l.isEmpty || r.isEmpty) return '$l$r';
  return _wide(l, last: true) || _wide(r) ? '$l$r' : '$l $r';
}

/// A cell of a table: the ruled lines around it, as numbers of [_Grid]
/// lines. A side without a line is -1.
class _Cell {
  _Cell(
    this.top,
    this.bottom,
    this.left,
    this.right,
    this.grid, {
    this.stretched = false,
  });

  final int top;
  final int bottom;
  final int left;
  final int right;
  final _Grid grid;

  /// Whether a shorter line inside it was passed over.
  bool stretched;

  /// How many of its characters were found beyond such a line or an underline.
  int guessed = 0;

  /// How many others are in it only because a small frame was left out.
  int framed = 0;
  final glyphs = <Glyph>[];

  double get upper => grid.horizontal[top].at;
  double get lower => grid.horizontal[bottom].at;
  double get start =>
      left < 0 ? double.negativeInfinity : grid.verticals[left].at;
  double get end => right < 0 ? double.infinity : grid.verticals[right].at;

  @override
  bool operator ==(Object other) =>
      other is _Cell &&
      other.top == top &&
      other.bottom == bottom &&
      other.left == left &&
      other.right == right;

  @override
  int get hashCode => Object.hash(top, bottom, left, right);

  /// Whether [other], of another grid, has the same lines above and below,
  /// and no shorter line was passed over for it.
  bool isAt(_Cell? other) =>
      other != null &&
      !other.stretched &&
      other.upper == upper &&
      other.lower == lower;

  /// The height of its text.
  late final double textUpper = glyphs
      .map((g) => g.centerY + g.size / 2)
      .reduce(math.max);
  late final double textLower = glyphs
      .map((g) => g.centerY - g.size / 2)
      .reduce(math.min);

  late final lines = _sortedLines(glyphs);

  /// Its lines are read as one word, see [_isDownwards].
  bool downwards = false;

  late final String text = lines
      .map((l) => l.text.replaceAll(cellMark.trim(), '｜'))
      .join(downwards ? '' : lineMark);
}

/// The ruled lines of a page.
class _Grid {
  _Grid(List<Rule> horizontal, List<Rule> verticals)
    : horizontal = _merge(horizontal, dashes: 8),
      verticals = _merge(verticals);

  _Grid._(this.horizontal, this.verticals);

  /// This without some of its [horizontal] lines and [uprights].
  _Grid without(Set<Rule> lines, [Set<Rule> uprights = const {}]) => _Grid._(
    [
      for (final r in horizontal)
        if (!lines.contains(r)) r,
    ],
    [
      for (final r in verticals)
        if (!uprights.contains(r)) r,
    ],
  );

  final List<Rule> horizontal;
  final List<Rule> verticals;

  /// Whether [cellAt] found a line that may or may not be the edge of a cell.
  bool unclear = false;

  /// Lines that lie on each other or continue each other as one, sorted.
  /// Dots and dashes of one line may stand [dashes] apart. Not for upright
  /// lines: strokes in the rows of a table would join.
  static List<Rule> _merge(List<Rule> rules, {double dashes = 2}) {
    final sorted = [
      for (final r in rules)
        if (r.at.isFinite && r.from.isFinite && r.to.isFinite) r,
    ]..sort((a, b) => a.at.compareTo(b.at));
    final out = <Rule>[];
    for (var i = 0; i < sorted.length;) {
      var j = i + 1;
      while (j < sorted.length && sorted[j].at - sorted[j - 1].at < 1) {
        j++;
      }
      final group = sorted.sublist(i, j)
        ..sort((a, b) => a.from.compareTo(b.from));
      var last = group.first;
      final at = group.first.at;
      var short = group.first.to - group.first.from < 12;
      for (final r in group.skip(1)) {
        final dash = r.to - r.from < 12;
        final gap = short && dash ? dashes : 2;
        short = dash;
        if (r.from <= last.to + gap) {
          if (r.to > last.to) last = (at: at, from: last.from, to: r.to);
        } else {
          out.add((at: at, from: last.from, to: last.to));
          last = r;
        }
      }
      out.add((at: at, from: last.from, to: last.to));
      i = j;
    }
    return [
      for (final r in out)
        if (r.to - r.from >= 6) r,
    ];
  }

  /// The cell around a point, or null when there is none: a line above and
  /// below, and at least one at its side.
  _Cell? cellAt(double x, double y) {
    bool passes(Rule r) => x >= r.from - 1 && x <= r.to + 1;
    int next(int i, int step) {
      do {
        i += step;
      } while (i >= 0 && i < horizontal.length && !passes(horizontal[i]));
      return i;
    }

    var top = 0;
    while (top < horizontal.length && horizontal[top].at <= y) {
      top++;
    }
    var bottom = next(top, -1);
    top = next(top - 1, 1);
    if (bottom < 0 || top >= horizontal.length) return null;
    // Only lines as high as the cell: not strokes or marks inside it.
    final height = horizontal[top].at - horizontal[bottom].at;
    var (left, right) = _around(verticals, x, y, length: 0.8 * height);
    if (left < 0 && right < 0) return null;
    // Pieces of one upright line are the same side.
    while (left > 0 && verticals[left - 1].at == verticals[left].at) {
      left--;
    }
    while (right > 0 && verticals[right - 1].at == verticals[right].at) {
      right--;
    }
    final start = left < 0 ? null : verticals[left].at;
    final end = right < 0 ? null : verticals[right].at;
    // Whether the next columns have a line at the same height: the lines
    // between two rows can be drawn in each column.
    bool goesOn(int i) {
      final at = horizontal[i].at;
      for (final step in [-1, 1]) {
        for (var k = i + step; k >= 0 && k < horizontal.length; k += step) {
          final o = horizontal[k];
          if ((o.at - at).abs() >= 1) break;
          if (start != null && o.to < start + 1) return true;
          if (end != null && o.from > end - 1) return true;
        }
      }
      return false;
    }

    // Whether a line reaches the sides, null if it is an open question. With
    // one side only it is then taken for the edge.
    bool? edge(int i) {
      final r = horizontal[i];
      final before = start == null ? 0.0 : math.max(0.0, r.from - start);
      final after = end == null ? 0.0 : math.max(0.0, end - r.to);
      if (before <= 5 && after <= 5) return true;
      final inside =
          (start == null || r.from > start - 1) &&
          (end == null || r.to < end + 1);
      final gaps = before + after;
      if (inside && gaps > 0.2 * (r.to - r.from + gaps) && !goesOn(i)) {
        return false;
      }
      return start == null || end == null ? true : null;
    }

    // A line much shorter than the cell is not its edge: a line under some
    // words. Then the edge is further away. One that nearly fills the cell, or
    // goes on in the next column, may be the line between two rows: no cell,
    // if it has two sides.
    // The sides stay: a longer cell could reach over the next column.
    for (var tries = 0; tries < 10; tries++) {
      final (above, below) = (edge(top), edge(bottom));
      if (above == null || below == null) {
        unclear = true;
        return null;
      }
      if (above && below) {
        return _Cell(top, bottom, left, right, this, stretched: tries > 0);
      }
      if (!above) top = next(top, 1);
      if (!below) bottom = next(bottom, -1);
      if (bottom < 0 || top >= horizontal.length) return null;
    }
    return null;
  }

  /// The nearest lines before and after [at] that pass [across].
  static (int, int) _around(
    List<Rule> rules,
    double at,
    double across, {
    double length = 0,
  }) {
    var (before, after) = (-1, -1);
    for (final (i, r) in rules.indexed) {
      if (r.to - r.from < length) continue;
      if (across < r.from - 1 || across > r.to + 1) continue;
      if (r.at <= at) {
        before = i;
      } else {
        after = i;
        break;
      }
    }
    return (before, after);
  }
}

/// [grid] without the small frames around the text of one cell, such as a
/// number in a box of its own; [cellOf] has the cells of [glyphs]. The cell
/// around it has two sides and no other line between them, so that the frame
/// meets none, and there is no line between rows beside it: else the text could
/// belong to one of them only.
_Grid _withoutFrames(_Grid grid, List<Glyph> glyphs, List<_Cell?> cellOf) {
  // Lines of nearly the same height have become one.
  bool near(double a, double b) => (a - b).abs() < 2;
  final frames = <_Cell, ({List<Rule> flat, List<Rule> upright})>{};
  for (final c in {...cellOf}) {
    if (c == null || c.left < 0 || c.right < 0) continue;
    final flat = [grid.horizontal[c.top], grid.horizontal[c.bottom]];
    if (!flat.every((r) => near(r.from, c.start) && near(r.to, c.end))) {
      continue;
    }
    // Not by index: pieces of one upright line have the same one in a cell.
    final upright = [
      for (final r in _between(grid.verticals, c.start - 1, c.end + 1))
        if ((r.at == c.start || r.at == c.end) &&
            near(r.from, c.lower) &&
            near(r.to, c.upper))
          r,
    ];
    if (upright.length == 2) frames[c] = (flat: flat, upright: upright);
  }
  if (frames.isEmpty) return grid;
  _Grid leaveOut(Iterable<_Cell> cells) => grid.without(
    {for (final c in cells) ...frames[c]!.flat},
    {for (final c in cells) ...frames[c]!.upright},
  );
  final rest = leaveOut(frames.keys);
  final aroundOf = <_Cell, _Cell>{};
  for (final c in frames.keys) {
    final around = rest.cellAt((c.start + c.end) / 2, (c.lower + c.upper) / 2);
    if (around == null || around.left < 0 || around.right < 0) continue;
    final (low, high) = (around.lower + 1, around.upper - 1);
    if (_between(grid.verticals, around.start + 1, around.end - 1).any(
      (r) => r.to > low && r.from < high && !frames[c]!.upright.contains(r),
    )) {
      continue;
    }
    // One as wide as the cell, with other text above or below, can be a row
    // with a line around it.
    if (c.end - c.start > 0.8 * (around.end - around.start) &&
        glyphs.any(
          (g) =>
              g.centerX > around.start &&
              g.centerX < around.end &&
              g.centerY > low &&
              g.centerY < high &&
              (g.centerY < c.lower || g.centerY > c.upper),
        )) {
      continue;
    }
    aroundOf[c] = around;
  }
  // The lines of a frame that stays can be those between rows, so that others
  // beside it stay too.
  final notRows = {
    for (final c in aroundOf.keys) ...frames[c]!.flat,
    ..._underlines(grid, glyphs),
  };
  final left = [
    for (final MapEntry(key: c, value: around) in aroundOf.entries)
      if (_between(
        grid.horizontal,
        around.lower + 1,
        around.upper - 1,
      ).every(notRows.contains))
        c,
  ];
  return left.isEmpty ? grid : leaveOut(left);
}

/// Those of [rules], which are sorted, that lie between [low] and [high].
Iterable<Rule> _between(List<Rule> rules, double low, double high) sync* {
  var (a, b) = (0, rules.length);
  while (a < b) {
    final middle = (a + b) ~/ 2;
    if (rules[middle].at > low) {
      b = middle;
    } else {
      a = middle + 1;
    }
  }
  for (; a < rules.length && rules[a].at < high; a++) {
    yield rules[a];
  }
}

/// The tables among [cells]: groups that share ruled lines and have at
/// least one row with two cells. A frame around text is not a table.
List<List<_Cell>> _tables(Set<_Cell> cells) {
  final parent = <int, int>{};
  int find(int i) {
    while (parent[i] != null && parent[i] != i) {
      i = parent[i]!;
    }
    return i;
  }

  for (final c in cells) {
    parent.putIfAbsent(c.top, () => c.top);
    parent.putIfAbsent(c.bottom, () => c.bottom);
    parent[find(c.top)] = find(c.bottom);
  }
  final groups = <int, List<_Cell>>{};
  for (final c in cells) {
    (groups[find(c.top)] ??= []).add(c);
  }
  return [
    for (final g in groups.values)
      if (g.any(
        (a) => g.any(
          (b) =>
              a.start != b.start &&
              math.min(a.upper, b.upper) - math.max(a.lower, b.lower) > 1,
        ),
      ))
        g,
  ];
}

/// Characters that are often an entry of their own: an answer, a direction, a
/// kind of disaster.
final _alone = RegExp(
  '^[可否有無要不済未適良優大中小上下左右東西南北男女高低新旧内外'
  '洪土津潮震火雪風水地空満開閉休]+\$',
);

/// Whether [cell] holds one word written downwards, such as a district
/// beside its shelters: single kana or kanji near each other, and more ruled
/// rows [beside] them than characters. With one row for each they can be
/// entries of their own.
bool _isDownwards(_Cell cell, List<_Cell> beside) {
  final lines = cell.lines;
  for (final (i, l) in lines.indexed) {
    if (l.text.runes.length != 1) return false;
    if (!_kana(l.text) && !_kanji(l.text)) return false;
    // Also false for vertical writing, which has no height here (NaN).
    if (i > 0 && !(lines[i - 1].y - l.y < 3.2 * l.size)) return false;
  }
  if (_alone.hasMatch(lines.map((l) => l.text).join())) return false;
  // The cells below each other in each column.
  final rows = <double, int>{};
  for (final o in beside) {
    rows.update(o.start, (n) => n + 1, ifAbsent: () => 1);
  }
  return rows.values.any((n) => n > lines.length);
}

/// The rows of a table from top to bottom.
Iterable<String> _rows(List<_Cell> table) sync* {
  for (final a in table) {
    if (a.lines.length < 2) continue;
    a.downwards = _isDownwards(a, [
      for (final b in table)
        if (a != b &&
            math.min(a.upper, b.upper) - math.max(a.lower, b.lower) > 1)
          b,
    ]);
  }
  final filled = [
    for (final c in table)
      if (c.text.isNotEmpty) c,
  ]..sort((a, b) => a.start.compareTo(b.start));
  final start = table.map((c) => c.start).reduce(math.min);
  // A row is as high as its lowest cells; higher cells span several.
  final bands = {for (final c in filled) (c.upper, c.lower)}.toList()
    ..sort((a, b) => b.$1.compareTo(a.$1));
  bool holds((double, double) a, (double, double) b) =>
      b.$1 <= a.$1 + 1 && b.$2 >= a.$2 - 1;
  final kept = <(double, double)>[];
  for (final band in bands) {
    if (bands.any((b) => holds(band, b) && !holds(b, band))) continue;
    // Of several with nearly the same height one stays.
    if (kept.any((b) => holds(band, b))) continue;
    kept.add(band);
    final (upper, lower) = band;
    final middle = (upper + lower) / 2;
    final row = [
      for (final c in filled)
        if (c.upper > middle && c.lower < middle) c,
    ];
    // Empty cells stay as empty places, or the next cell would seem to
    // stand under another heading.
    final cells = <String>[];
    var edge = start;
    for (final c in row) {
      final grid = c.grid;
      while (edge.isFinite && edge < c.start - 3) {
        final empty = grid.cellAt(edge + 2, middle);
        if (empty == null || empty.right < 0) break;
        final next = grid.verticals[empty.right].at;
        if (next > c.start + 3) break;
        cells.add('');
        edge = next;
      }
      cells.add(c.text);
      edge = c.right < 0 ? double.infinity : grid.verticals[c.right].at;
    }
    yield cells.join(cellMark).trim();
  }
}

/// A line of text in a cell; [y] is its height on the page.
typedef _CellLine = ({
  String text,
  double y,
  double left,
  double right,
  double size,
});

/// The lines of text inside one cell, by place.
List<_CellLine> _sortedLines(List<Glyph> glyphs) {
  final vertical = glyphs.where((g) => g.vertical).length * 2 > glyphs.length;
  double line(Glyph g) => vertical ? -g.centerX : -g.centerY;
  final sorted = [...glyphs]..sort((a, b) => line(a).compareTo(line(b)));
  final out = <_CellLine>[];
  for (var i = 0; i < sorted.length;) {
    var j = i + 1;
    while (j < sorted.length &&
        line(sorted[j]) - line(sorted[j - 1]) < 0.35 * sorted[j].size) {
      j++;
    }
    final one = sorted.sublist(
      i,
      j,
    )..sort((a, b) => vertical ? b.y.compareTo(a.y) : a.left.compareTo(b.left));
    i = j;
    final text = _text(one, columns: false);
    if (text.isEmpty) continue;
    out.add((
      text: text,
      y: vertical ? double.nan : one.first.centerY,
      left: one.first.left,
      right: one.map((g) => g.right).reduce(math.max),
      size: one.first.size,
    ));
  }
  return out;
}

/// The text of the characters of one line, with a space or a [cellMark]
/// where they stand apart.
String _text(List<Glyph> line, {required bool columns}) {
  final out = StringBuffer();
  Glyph? last;
  var space = false;
  for (final g in line) {
    final text = g.text.trim();
    if (text.isEmpty) {
      space = true;
      continue;
    }
    if (last != null) {
      final gap =
          (g.vertical ? last.y - last.size - g.y : g.left - last.right) /
          math.max(g.size, last.size);
      final wide = _wide(last.text, last: true) && _wide(g.text);
      if (columns && gap > 2) {
        out.write(cellMark);
      } else if (gap > (wide ? 0.8 : 0.2) || space && gap > -0.5) {
        out.write(' ');
      }
    }
    out.write(g.text.trim());
    last = g;
    space = false;
  }
  return '$out';
}

/// A line of text outside tables.
class _Line {
  _Line(this.glyphs, this.text);
  final List<Glyph> glyphs;
  final String text;

  late final double left = glyphs.map((g) => g.left).reduce(math.min);
  late final double right = glyphs.map((g) => g.right).reduce(math.max);
  late final double y = glyphs.first.y;
  late final double size = glyphs.map((g) => g.size).reduce(math.max);
  late final bool vertical = glyphs.first.vertical;
  late final int columns = cellMark.allMatches(text).length + 1;
}

/// The lines of [glyphs], in drawing order.
List<_Line> _freeLines(List<Glyph> glyphs) {
  final out = <_Line>[];
  var line = <Glyph>[];
  void end() {
    final text = _text(line, columns: true);
    final shown = [
      for (final g in line)
        if (g.text.trim().isNotEmpty) g,
    ];
    if (shown.isNotEmpty) out.add(_Line(shown, text));
    line = [];
  }

  for (final g in glyphs) {
    if (line.isNotEmpty) {
      final last = line.last;
      final size = math.max(last.size, g.size);
      final same =
          g.vertical == last.vertical &&
          (g.vertical
              ? (g.x - last.x).abs() < 0.5 * size && g.y < last.y + 0.5 * size
              : (g.y - last.y).abs() < 0.5 * size &&
                    g.left > last.right - 1.5 * size);
      if (!same) end();
    }
    line.add(g);
  }
  end();
  return _interleaved(out);
}

/// [lines] with those joined that were drawn in several goes, one filling
/// the gaps of the other: a line with some words in bold.
List<_Line> _interleaved(List<_Line> lines) {
  final out = <_Line>[];
  final at = <int, List<int>>{};
  for (final l in lines) {
    final key = l.y.round();
    var joined = false;
    for (final i in [for (var k = key - 1; k <= key + 1; k++) ...?at[k]]) {
      final o = out[i];
      if (l.vertical || o.vertical) continue;
      if ((l.y - o.y).abs() > 0.2 * l.size) continue;
      // They reach into each other, and no two characters overlap.
      if (l.left > o.right || o.left > l.right) continue;
      final all = [...o.glyphs, ...l.glyphs]
        ..sort((a, b) => a.left.compareTo(b.left));
      var free = true;
      for (var j = 1; j < all.length && free; j++) {
        free = all[j].left > all[j - 1].right - 0.4 * all[j].size;
      }
      if (!free) continue;
      out[i] = _Line(all, _text(all, columns: true));
      joined = true;
      break;
    }
    if (joined) continue;
    (at[key] ??= []).add(out.length);
    out.add(l);
  }
  return out;
}

/// A line that starts something new: a list mark, a number, a note.
final _starts = RegExp(
  r'^([・•●○◎◆◇■□▪▶▷►★☆※＊*\-－–]|[①-⑳❶-❿Ⅰ-Ⅻ]|[(（]?[0-9０-９]{1,2}[)）.．、 ]|[【〔「『〇])',
);
final _ends = RegExp(r'[。．！？!?.:：][）)」』】〕]*$');

/// [lines] with the lines that a paragraph wrapped joined again: only after
/// a `、`, or within a sentence of a printed paragraph. Anything else can be
/// the entries of a list and stays apart, as do characters [framed] by ruled
/// lines, and lines with one of the [rules] between them.
List<String> _paragraphs(
  List<_Line> lines,
  Set<Glyph> framed,
  List<Rule> rules,
) {
  bool ruled(_Line a, _Line b) =>
      a.glyphs.any(framed.contains) ||
      b.glyphs.any(framed.contains) ||
      rules.any(
        (r) =>
            r.at < a.glyphs.first.centerY &&
            r.at > b.glyphs.first.centerY &&
            r.from < math.min(a.right, b.right) &&
            r.to > math.max(a.left, b.left),
      );
  // The right edge of the paragraph so far.
  var edge = 0.0;
  // Whether each line stands where the line before could go on.
  final follows = [
    for (final (i, l) in lines.indexed)
      () {
        final p = i == 0 ? l : lines[i - 1];
        final follows =
            i > 0 &&
            !l.vertical &&
            !p.vertical &&
            l.columns == 1 &&
            p.columns == 1 &&
            (l.size - p.size).abs() < 0.1 * p.size &&
            p.y - l.y > 0 &&
            p.y - l.y < 2.2 * p.size &&
            (l.left - p.left).abs() < 2.5 * p.size &&
            !_starts.hasMatch(l.text) &&
            !_ends.hasMatch(p.text) &&
            // The line before is full: no line of the paragraph is longer.
            p.right >= math.max(edge, l.right) - 0.5 * p.size &&
            p.right - p.left > 12 * p.size &&
            !_alike(p, l) &&
            !ruled(p, l);
        edge = follows ? math.max(edge, p.right) : 0;
        return follows;
      }(),
  ];
  final prose = [for (final l in lines) _isProse(l.text)];
  // Whether each line is part of a sentence that ends in it or in the lines
  // that follow.
  final sentence = List.filled(lines.length, false);
  for (var i = lines.length - 1; i >= 0; i--) {
    final text = lines[i].text.replaceAll(_brackets, '');
    sentence[i] =
        prose[i] &&
        (text.contains('。') ||
            i + 1 < lines.length && follows[i + 1] && sentence[i + 1]);
  }
  // Whether [p] is as long as the lines of a printed page: two more lines are
  // as long, and none of them has the same words. The entries of a list are
  // shorter, or of different lengths.
  bool printed(_Line p) {
    bool long(_Line l) => l.right - l.left > 29.5 * l.size;
    if (!long(p)) return false;
    final others = [
      for (final l in lines)
        if (l != p &&
            l.columns == 1 &&
            !l.vertical &&
            (l.right - p.right).abs() < 0.5 * p.size &&
            long(l))
          l,
    ];
    return others.length >= 2 && !others.any((l) => _alike(l, p));
  }

  final out = <String>[];
  for (final (i, l) in lines.indexed) {
    final p = i == 0 ? l : lines[i - 1];
    if (follows[i] &&
        (p.text.trimRight().endsWith('、') ||
            sentence[i] &&
                prose[i - 1] &&
                // A note in brackets ends an entry more often than a line.
                !_noteEnd.hasMatch(p.text) &&
                printed(p))) {
      out.last = _join(out.last, l.text);
    } else {
      out.add(l.text);
    }
  }
  return out;
}

/// Text in brackets: a note to an entry can be a sentence.
final _brackets = RegExp('[（(「『【〔][^（(「『【〔）)」』】〕]*[）)」』】〕]');
final _noteEnd = RegExp(r'[)）]\s*$');
final _notes = RegExp('[（(][^（()）]*[)）]');
final _hiragana = RegExp('[ぁ-ん]');

/// Whether [text] reads like a sentence: a quarter of it is hiragana, not
/// counting what stands in brackets. Names and addresses have less. A name
/// with its address in brackets is no sentence: more than half stands in them.
bool _isProse(String text) {
  final outside = text.replaceAll(_brackets, '').replaceAll(' ', '');
  final notes = _notes.allMatches(text).fold(0, (n, m) => n + m[0]!.length);
  return outside.isNotEmpty &&
      4 * _hiragana.allMatches(outside).length >= outside.length &&
      2 * notes <= text.length;
}

/// Whether two lines have the same characters at the same places, such as
/// 洪水のときは東小学校へ and 津波のときは西小学校へ: entries of a list.
bool _alike(_Line a, _Line b) {
  final (s, t) = (a.text, b.text);
  final n = math.min(s.length, t.length);
  var same = 0;
  for (var i = 0; i < n; i++) {
    if (s[i] == t[i]) same++;
  }
  return same > 0.3 * n;
}
