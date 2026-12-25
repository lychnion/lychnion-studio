import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

import 'limited.dart';

// Turns a web page into lines of text and the lines into passages, the
// same way lychnion-data/tool/build_package.py does for Lychnion's own
// guides: headings start a new passage, a passage holds up to 420
// characters, very short ones (menus, captions) are dropped.

/// Longest passage, in characters.
const maxPassageChars = 420;

/// Shorter passages carry no usable guidance.
const minPassageChars = 25;

/// The most characters of one heading; no real one is so long.
const maxHeadingChars = 200;

/// A heading line in the extracted text starts with this.
const headingMark = '## ';

const _block = {
  'p', 'li', 'div', 'tr', 'br', 'td', 'th', 'dd', 'dt', 'section', //
  'article', 'ul', 'ol', 'dl', 'table', 'blockquote', 'pre', 'figure',
  'figcaption', 'details', 'summary', 'aside', 'address', 'hr',
};
const _heading = {'h1', 'h2', 'h3', 'h4', 'h5', 'h6'};

/// Never text people read: scripts, menus, furigana (ruby text), struck
/// out text.
const _skip = {
  'script', 'style', 'noscript', 'template', 'svg', 'nav', 'rt', 'rp', //
  'del', 's', 'select', 'button', 'iframe', 'object',
};

/// Page header and footer: skipped around the main part of a page, kept
/// inside it (an article's header often holds its title).
const _pageFrame = {'header', 'footer'};

/// Page furniture on Japanese government sites, not content.
const _dropLines = {
  '子項目を開閉',
  'この記事で伝えたいトピックス',
  '関連リンク',
  'ページの先頭へ',
  '印刷',
  'このページの本文へ移動',
};

/// A web page: its title and its text, headings marked with `## `.
class PageText {
  const PageText(
    this.title,
    this.text, {
    this.outside = const [],
    this.markedHidden = false,
    this.hiddenSize = 0,
    this.hiddenProse = 0,
  });
  final String title;
  final String text;

  /// The text around the main part, which is not in [text], headings marked
  /// the same way: a warning can stand there. When [text] is the whole page,
  /// that of its headers and footers. In parts, cut where the main part, a
  /// header or a footer begins or ends: a heading does not reach further.
  final List<String> outside;

  /// Whether the page as a whole is marked hidden, on `<html>` or `<body>`.
  /// It is read all the same: a page saved while a dialog was open looks so.
  final bool markedHidden;

  /// How many characters, without spaces, stand in parts of the page marked
  /// hidden, which are left out; and how many of them not in links (many
  /// sites have a hidden menu of links, such as one for languages).
  final int hiddenSize, hiddenProse;
}

/// How long reading one web page may take after it is here, and how much the
/// program's memory may grow meanwhile. More is refused.
class PageLimits {
  const PageLimits({
    this.time = const Duration(seconds: 30),
    this.memoryBytes = 1 << 30,
  });
  final Duration time;
  final int memoryBytes;
}

/// [pageText] in an isolate of its own, within [limits]: the time and memory
/// the html package needs can grow much faster than the page. Throws
/// [WorkStopped].
Future<PageText> readPageText(
  String source, {
  PageLimits limits = const PageLimits(),
}) => runLimited(
  pageText,
  source,
  time: limits.time,
  memoryBytes: limits.memoryBytes,
);

/// The text of an HTML page: its main part when it marks one (`<main>`,
/// `role="main"` or `<article>`, the largest one) and that holds most of
/// the page's text, else the whole page; without menus, scripts and
/// text marked hidden (the `hidden` attribute or `aria-hidden="true"`).
/// Text hidden only by CSS, form fields and invisible characters stay, and
/// so does a page marked hidden as a whole ([PageText.markedHidden]).
/// The text around the main part comes separately ([PageText.outside]).
PageText pageText(String source) {
  final doc = html.parse(source);
  final body = doc.body;
  final sizes = _textSizes(doc.documentElement);
  final all = sizes[body] ?? 0;
  Element? root = body;
  var size = 0;
  for (final e in _all(
    doc.documentElement,
    (e) =>
        e.localName == 'main' ||
        e.localName == 'article' ||
        e.attributes['role'] == 'main',
  )) {
    final n = sizes[e] ?? 0;
    if (n > size) (root, size) = (e, n);
  }
  // A small "main" (a card, a teaser) would leave most of the page out.
  if (size < all * 0.2) root = body;
  final out = StringBuffer();
  if (root != null) _walk(root, out, page: identical(root, body));
  final outside = <String>[];
  if (body != null && identical(root, body)) {
    for (final e in _frames(body)) {
      final part = StringBuffer();
      _walk(e, part, page: false);
      outside.add(part.toString());
    }
  } else if (body != null && !identical(root, doc.documentElement)) {
    // The page's header too: sites put urgent notices there.
    final part = StringBuffer();
    void cut() {
      outside.add(part.toString());
      part.clear();
    }

    _walk(body, part, page: false, except: root, onBreak: cut);
    cut();
  }
  final title = _shortText(
    _all(
      doc.documentElement,
      (e) => e.localName == 'title',
      all: true,
    ).firstOrNull,
  );
  final (hiddenSize, hiddenProse) = _hiddenSizes(body);
  final h1 = _shortText(_all(root, (e) => e.localName == 'h1').firstOrNull);
  return PageText(
    title.isNotEmpty ? title : h1,
    out.toString(),
    outside: outside,
    markedHidden: [
      doc.documentElement,
      body,
    ].any((e) => e != null && _hidden(e)),
    hiddenSize: hiddenSize,
    hiddenProse: hiddenProse,
  );
}

/// How much text the parts of [body] marked hidden hold, without spaces,
/// scripts and menus: all of it, and that not in links. A loop, not
/// recursion, like [_textSizes].
(int, int) _hiddenSizes(Element? body) {
  var (all, prose) = (0, 0);
  final stack = <(Node, bool, bool)>[if (body != null) (body, false, false)];
  while (stack.isNotEmpty) {
    final (node, inside, link) = stack.removeLast();
    if (node is Text) {
      if (!inside) continue;
      final n = node.data.replaceAll(RegExp(r'\s+'), '').runes.length;
      all += n;
      if (!link) prose += n;
    } else if (node is Element && !_skip.contains(node.localName)) {
      final hidden = inside || _pruned(node);
      final a = link || node.localName == 'a';
      for (final c in node.nodes) {
        stack.add((c, hidden, a));
      }
    }
  }
  return (all, prose);
}

/// How much text each element holds, without spaces, in one pass from
/// the leaves up. Only text people read counts: scripts, menus and hidden
/// parts do not. A loop, not recursion (the html package's `text` recurses
/// and overflows on deeply nested pages).
Map<Element, int> _textSizes(Element? root) {
  final sizes = <Element, int>{};
  if (root == null) return sizes;
  // Each element twice: first to add its children, then (done) to sum.
  final stack = <(Element, bool)>[(root, false)];
  while (stack.isNotEmpty) {
    final (e, done) = stack.removeLast();
    if (_pruned(e)) {
      sizes[e] = 0;
      continue;
    }
    if (!done) {
      stack.add((e, true));
      for (final c in e.children) {
        stack.add((c, false));
      }
      continue;
    }
    var n = 0;
    for (final node in e.nodes) {
      if (node is Text) {
        n += node.data.replaceAll(RegExp(r'\s+'), '').length;
      } else if (node is Element) {
        n += sizes[node] ?? 0;
      }
    }
    sizes[e] = n;
  }
  return sizes;
}

/// Never read, with everything inside it. The page itself is, also when it is
/// marked hidden ([PageText.markedHidden]).
bool _pruned(Element e) =>
    _skip.contains(e.localName) || _hidden(e) && !_isPage(e);

/// Whether [e] is the page's own `<html>` or `<body>`.
bool _isPage(Element e) =>
    e.parentNode is Document ||
    e.localName == 'body' && e.parentNode?.parentNode is Document;

/// The elements under [root] (and [root]) that [test] picks, in page
/// order, not inside skipped or hidden parts unless [all]. A loop, not
/// recursion, like [_textSize].
List<Element> _all(
  Element? root,
  bool Function(Element) test, {
  bool all = false,
}) {
  final out = <Element>[];
  if (root == null) return out;
  final stack = <Element>[root];
  while (stack.isNotEmpty) {
    final e = stack.removeLast();
    if (!all && _pruned(e)) continue;
    if (test(e)) out.add(e);
    stack.addAll(e.children.reversed);
  }
  return out;
}

/// The text of a small element (a title or a heading), at most about
/// 1,000 characters; read in a loop, skipping hidden parts.
String _shortText(Element? e) {
  if (e == null) return '';
  final out = StringBuffer();
  final stack = <Node>[e];
  while (stack.isNotEmpty && out.length < 1000) {
    final node = stack.removeLast();
    if (node is Text) {
      out.write(node.data);
    } else if (node is Element && (identical(node, e) || !_pruned(node))) {
      stack.addAll(node.nodes.reversed);
    }
  }
  return oneLine(out.toString());
}

bool _hidden(Element e) =>
    e.attributes.containsKey('hidden') || e.attributes['aria-hidden'] == 'true';

/// The page headers and footers in [body], not those inside another one.
List<Element> _frames(Element body) {
  final out = <Element>[];
  final stack = [...body.children.reversed];
  while (stack.isNotEmpty) {
    final e = stack.removeLast();
    if (_pruned(e)) continue;
    if (_pageFrame.contains(e.localName)) {
      out.add(e);
    } else {
      stack.addAll(e.children.reversed);
    }
  }
  return out;
}

/// Writes the text of [root], without the element [except]; a loop, not
/// recursion, so deeply nested pages cannot overflow the stack. [onBreak]
/// is called where [except], a header or a footer begins or ends.
void _walk(
  Element root,
  StringBuffer out, {
  required bool page,
  Element? except,
  void Function()? onBreak,
}) {
  // Work items: a node to visit, or text to write after an element.
  final stack = <Object>[...root.nodes.reversed];
  var pre = 0;
  while (stack.isNotEmpty) {
    final item = stack.removeLast();
    if (item is void Function()) {
      item();
      continue;
    }
    if (item is String) {
      if (item == '</pre>') {
        pre--;
      } else {
        out.write(item);
      }
      continue;
    }
    if (item is Text) {
      out.write(
        pre > 0 ? item.data : item.data.replaceAll(RegExp(r'\s+'), ' '),
      );
      continue;
    }
    if (item is! Element) continue;
    if (identical(item, except)) {
      onBreak?.call();
      continue;
    }
    final tag = item.localName ?? '';
    if (_pruned(item)) continue;
    if (_pageFrame.contains(tag)) {
      if (page) continue;
      if (onBreak != null) {
        onBreak();
        stack.add(onBreak);
      }
    }
    if (_heading.contains(tag)) {
      out.write('\n$headingMark');
      stack.add('\n');
    } else if (_block.contains(tag)) {
      out.write('\n');
      stack.add('\n');
    }
    if (tag == 'pre') {
      pre++;
      stack.add('</pre>');
    }
    stack.addAll(item.nodes.reversed);
  }
}

/// [s] with every run of spaces and line breaks made one space.
String oneLine(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

final _spaces = RegExp(r'[ \t\u3000\u00a0]+');

/// The non-empty lines of [text], with runs of spaces made one, without
/// page furniture unless [keepFurniture].
List<String> cleanLines(String text, {bool keepFurniture = false}) => [
  for (final raw in text.split('\n'))
    if (raw.replaceAll(_spaces, ' ').trim() case final line
        when line.isNotEmpty &&
            line != '##' &&
            (keepFurniture || !isFurniture(line)))
      line,
];

/// Whether [line] is one of the few lines many sites repeat ("印刷").
bool isFurniture(String line) => _dropLines.contains(line);

/// A passage: its heading and its text.
typedef Passage = ({String heading, String text});

/// [line] cut at sentence ends into pieces of up to [max] characters
/// (a piece without a sentence end in reach is cut at [max]).
List<String> _pieces(String line, int max) {
  final chars = line.runes.toList();
  if (chars.length <= max) return [line];
  const ends = {0x3002, 0xff01, 0xff1f, 0x21, 0x3f}; // 。！？!?
  final out = <String>[];
  var start = 0;
  while (start < chars.length) {
    var end = start + max;
    if (end >= chars.length) {
      end = chars.length;
    } else {
      // The last sentence end in this window (only the window is read).
      for (var i = end - 1; i > start; i--) {
        final c = chars[i];
        if (ends.contains(c) ||
            (c == 0x2e && i + 1 < chars.length && chars[i + 1] == 0x20)) {
          end = i + 1;
          break;
        }
      }
    }
    final piece = String.fromCharCodes(chars, start, end).trim();
    if (piece.isNotEmpty) out.add(piece);
    start = end;
  }
  return out;
}

/// Groups [lines] into passages of up to [maxChars], each with the last
/// heading before it. Those shorter than [minChars] join the one before under
/// the same heading, which can make it about twice as long as [maxChars], or
/// are dropped. Dropped are also those whose heading is in [skipHeadings]
/// (`''`: before any heading). Every passage carries its heading, so of a
/// heading longer than [maxHeadingChars] the rest is text under it.
///
/// [onShort] gets each passage dropped for being short. [onSkip] gets each
/// heading in [skipHeadings] that is there, with each passage dropped for
/// it, or null when there is no text under it.
List<Passage> passages(
  List<String> lines, {
  int maxChars = maxPassageChars,
  int minChars = minPassageChars,
  Set<String> skipHeadings = const {},
  void Function(Passage)? onShort,
  void Function(String heading, Passage? p)? onSkip,
}) {
  var heading = '';
  final buf = <String>[];
  var size = 0; // characters in [buf]
  final out = <Passage>[];
  // The rule that [heading] matches, and that of each passage in [out].
  var rule = skipHeadings.contains('') ? '' : null;
  final rules = <String?>[];
  void flush() {
    if (buf.isEmpty) return;
    out.add((heading: heading, text: buf.join('\n')));
    rules.add(rule);
    buf.clear();
    size = 0;
  }

  for (final raw in lines) {
    var line = raw;
    if (line.startsWith(headingMark)) {
      flush();
      heading = line.substring(headingMark.length).trim();
      final h = skipHeadings.isEmpty ? '' : oneLine(heading);
      rule = skipHeadings.contains(h) ? h : null;
      if (rule != null) onSkip?.call(h, null);
      final chars = heading.runes;
      if (chars.length <= maxHeadingChars) continue;
      heading = String.fromCharCodes(chars.take(maxHeadingChars)).trim();
      line = String.fromCharCodes(chars.skip(maxHeadingChars)).trim();
    }
    for (final piece in _pieces(line, maxChars)) {
      final n = piece.runes.length;
      if (buf.isNotEmpty && size + n > maxChars) flush();
      buf.add(piece);
      size += n;
    }
  }
  flush();
  // A short passage right after another under the same heading (the end
  // of a long paragraph, the last line of a section) joins it, so its
  // instruction is not lost; other short passages (menus, captions) go. Where
  // a heading repeats, many can follow: once the joined text is longer than
  // any passage above can be (each line of one character, and the line
  // breaks), the next one starts a new passage.
  final kept = <Passage>[];
  int? previous; // index in [out] of the passage kept last
  for (final (i, p) in out.indexed) {
    if (rules[i] case final rule?) {
      onSkip?.call(rule, p);
    } else if (p.text.runes.length >= minChars) {
      kept.add(p);
      previous = i;
    } else if (previous == i - 1 && kept.last.heading == p.heading) {
      if (kept.last.text.runes.length >= 2 * maxChars) {
        kept.add(p);
      } else {
        final last = kept.removeLast();
        kept.add((heading: last.heading, text: '${last.text}\n${p.text}'));
      }
      previous = i;
    } else {
      onShort?.call(p);
    }
  }
  return kept;
}
