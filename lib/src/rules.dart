import 'dart:convert';

import 'extract.dart';

// Rules for one web site, so that its publisher drops the same menus and
// footers once and not in every draft. The names and meaning are those of
// lychnion-data's package manifests.

/// Which rules a file can hold.
const _known = {'skip_headings', 'drop_lines', 'end_marker'};

/// What to leave out of the pages of one site. Everything is compared with
/// runs of spaces made one, as in a draft.
class SiteRules {
  const SiteRules({
    this.skipHeadings = const {},
    this.dropLines = const {},
    this.endMarker,
  });

  /// Sections with exactly this heading go, up to the next heading of any
  /// level; `''` is the text before the first heading.
  final Set<String> skipHeadings;

  /// Lines of text with exactly this text go (never a heading: the text
  /// under it would end up under the heading before).
  final Set<String> dropLines;

  /// The first line (or heading) that contains this goes, with everything
  /// after it. A fixed line that many sites repeat ([isFurniture]) does not
  /// count, as in lychnion-data; only here it does when the marker is all of
  /// it.
  final String? endMarker;

  /// The rules in [text], the content of a rules file. Throws a
  /// [FormatException] that names what is wrong; an unknown name too, or a
  /// misspelled rule would do nothing.
  static SiteRules parse(String text) {
    final Object? v;
    try {
      v = jsonDecode(text);
    } on FormatException catch (e) {
      throw FormatException('not JSON (${e.message})');
    }
    if (v is! Map<String, Object?>) {
      throw const FormatException('not a JSON object');
    }
    final rules = v;
    for (final k in rules.keys) {
      if (!_known.contains(k)) {
        throw FormatException('no rule "$k" (there are ${_known.join(', ')})');
      }
    }
    Set<String> texts(String k) {
      final l = rules[k] ?? const <Object?>[];
      if (l is! List || l.any((e) => e is! String)) {
        throw FormatException('$k: a list of texts, ["…", "…"]');
      }
      return {for (final e in l) oneLine(e as String)};
    }

    final lines = texts('drop_lines');
    for (final l in lines) {
      if (l.isEmpty) throw const FormatException('drop_lines: an empty text');
      if (l.startsWith(headingMark.trim())) {
        throw FormatException(
          'drop_lines: "$l" is a heading: put it into skip_headings, '
          'without ##',
        );
      }
    }
    final headings = texts('skip_headings');
    for (final h in headings) {
      if (h.startsWith(headingMark.trim())) {
        throw FormatException('skip_headings: "$h": write it without ##');
      }
    }
    final end = rules['end_marker'];
    // An empty marker would be found in the first line and drop the page.
    if (end != null && (end is! String || oneLine(end).isEmpty)) {
      throw const FormatException('end_marker: one text, not empty');
    }
    return SiteRules(
      skipHeadings: headings,
      dropLines: lines,
      endMarker: end == null ? null : oneLine(end as String),
    );
  }
}

/// Why something is not in the passages, as written in the draft.
const tooShort = 'short';

/// The same, for the text around the part a page marks as its main one.
const outsideMain = 'outside the main part';

/// Something left out of the passages of a page. [why] is [tooShort],
/// [outsideMain] or the rule: `skip_headings "…"`, `drop_lines`, `end_marker "…"`.
typedef Dropped = ({String why, String heading, String text});

/// The passages of one page, what was left out, and which rules were used.
class RuledPage {
  RuledPage._(this.passages, this.dropped, this.used, this.endFound);
  final List<Passage> passages;
  final List<Dropped> dropped;

  /// The headings and lines of the rules that were on this page.
  final ({Set<String> headings, Set<String> lines}) used;

  /// Whether the end marker was on this page.
  final bool endFound;
}

/// The passages of a page with [text], after [rules]: first the end marker,
/// then the lines, then the headings.
RuledPage ruledPassages(String text, SiteRules rules) {
  final dropped = <Dropped>[];
  final usedHeadings = <String>{};
  final usedLines = <String>{};
  // Rules can name page furniture too: "ページの先頭へ" is a good end marker.
  var lines = cleanLines(text, keepFurniture: true);
  final marker = rules.endMarker;
  final end = marker == null
      ? -1
      : lines.indexWhere(
          (l) => isFurniture(l) ? l == marker : oneLine(l).contains(marker),
        );
  if (end >= 0) {
    dropped.add((
      why: 'end_marker "$marker"',
      heading: '',
      text: lines.skip(end).join('\n'),
    ));
    lines = lines.sublist(0, end);
  }
  final kept = <String>[];
  final gone = <String>[];
  for (final l in lines) {
    final line = oneLine(l);
    if (rules.dropLines.contains(line)) {
      usedLines.add(line);
      gone.add(l);
    } else if (!isFurniture(l)) {
      kept.add(l);
    }
  }
  if (gone.isNotEmpty) {
    dropped.add((why: 'drop_lines', heading: '', text: gone.join('\n')));
  }
  final found = passages(
    kept,
    skipHeadings: rules.skipHeadings,
    onSkip: (heading, p) {
      usedHeadings.add(heading);
      if (p != null) {
        dropped.add((
          why: 'skip_headings "$heading"',
          heading: p.heading,
          text: p.text,
        ));
      }
    },
    onShort: (p) =>
        dropped.add((why: tooShort, heading: p.heading, text: p.text)),
  );
  return RuledPage._(found, dropped, (
    headings: usedHeadings,
    lines: usedLines,
  ), end >= 0);
}
