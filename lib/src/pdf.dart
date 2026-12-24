import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:pdf_cos/pdf_cos.dart';

import 'jis.dart';
import 'jis_index.dart';
import 'pdf_font.dart';
import 'pdf_layout.dart';
import 'pdf_page.dart';
import 'pdf_unpack.dart';

// Reads the text of a PDF, or says why not. A PDF comes from the web like a
// page does, but its format is far larger: a small file can unpack to
// gigabytes or keep a reader busy for hours. So the work runs in an isolate
// of its own that is stopped when it takes too long or too much memory.

/// How much of a PDF is read. More is refused.
class PdfLimits {
  const PdfLimits({
    this.pages = 300,
    this.streamBytes = 64 << 20,
    this.totalBytes = 256 << 20,
    this.memoryBytes = 1 << 30,
    this.time = const Duration(seconds: 60),
  });

  final int pages;

  /// The largest part, and all parts together (without pictures), after
  /// they are unpacked.
  final int streamBytes;
  final int totalBytes;

  /// How much the program's memory may grow meanwhile.
  final int memoryBytes;
  final Duration time;
}

/// Why a PDF cannot be read.
class PdfProblem implements Exception {
  const PdfProblem(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The lines of one page of a PDF; [number] counts from 1.
typedef PdfPageText = ({int number, List<String> lines});

/// The text of a PDF. [notes] says what the publisher should check.
class PdfText {
  const PdfText({
    required this.title,
    required this.pages,
    required this.notes,
  });
  final String title;
  final List<PdfPageText> pages;
  final List<String> notes;
}

/// Whether [bytes] start like a PDF.
bool looksLikePdf(Uint8List bytes) =>
    bytes.length > 5 &&
    ascii.decode(bytes.sublist(0, 5), allowInvalid: true) == '%PDF-';

/// Reads the text of the PDF [bytes], or throws [PdfProblem].
Future<PdfText> readPdf(
  Uint8List bytes, {
  PdfLimits limits = const PdfLimits(),
}) async {
  final port = ReceivePort();
  final result = Completer<PdfText>();
  // It can fail before the isolate has started and anybody waits for it.
  result.future.ignore();
  void fail(String message) {
    if (!result.isCompleted) result.completeError(PdfProblem(message));
  }

  final memory = ProcessInfo.currentRss;
  port.listen((message) {
    switch (message) {
      case PdfText():
        if (!result.isCompleted) result.complete(message);
      case PdfProblem(:final message):
        fail(message);
      default:
        // An error the isolate did not catch, or its end without an answer.
        fail('the PDF is damaged or not made as the format says');
    }
  });
  Isolate? worker;
  // Dart cannot limit the memory of an isolate, so this looks at it.
  final watch = Timer.periodic(const Duration(milliseconds: 20), (_) {
    if (ProcessInfo.currentRss - memory > limits.memoryBytes) {
      worker?.kill(priority: Isolate.immediate);
      fail('the PDF needs too much memory (it may be made to do harm)');
    }
  });
  final deadline = Timer(limits.time, () {
    worker?.kill(priority: Isolate.immediate);
    fail('the PDF was not read within ${limits.time.inSeconds} s');
  });
  try {
    worker = await Isolate.spawn(
      _work,
      (port.sendPort, TransferableTypedData.fromList([bytes]), limits),
      onError: port.sendPort,
      onExit: port.sendPort,
    );
    return await result.future;
  } finally {
    watch.cancel();
    deadline.cancel();
    worker?.kill(priority: Isolate.immediate);
    port.close();
  }
}

void _work((SendPort, TransferableTypedData, PdfLimits) job) {
  final (port, data, limits) = job;
  Object answer;
  try {
    answer = _read(data.materialize().asUint8List(), limits);
  } on PdfProblem catch (e) {
    answer = e;
  } on CosPasswordException {
    answer = const PdfProblem(
      'the PDF is locked with a password; save a copy without one',
    );
  } on UnsupportedEncryptionException {
    answer = const PdfProblem(
      'the PDF is protected in a way this tool cannot read',
    );
  } on Object {
    answer = const PdfProblem(
      'the PDF is damaged or not made as the format says',
    );
  }
  Isolate.exit(port, answer);
}

PdfText _read(Uint8List bytes, PdfLimits limits) {
  _checkUnpacked(bytes, limits);
  final document = CosDocument.open(bytes);
  final reader = PageReader(document);
  final all = reader.pages(limits.pages);
  final count = all.length;
  if (count == 0) throw const PdfProblem('the PDF has no pages');
  if (count > limits.pages) {
    throw PdfProblem(
      'the PDF has more than ${limits.pages} pages; save the pages you need '
      'as a PDF of their own',
    );
  }
  var pages = <PdfPageText>[];
  final folios = <int, List<_Folio>>{};
  final covered = <int>[];
  final maybe = <int>[];
  final hidden = <int>[];
  final notes = <int>[];
  final turned = <int>[];
  final large = <int>[];
  final several = <int>[];
  final words = <int>[];
  final pictures = <int>[];
  final unreadable = <int>[];
  final damaged = <int>[];
  final cut = <int>[];
  final loose = <int>[];
  final shapes = <int>[];
  for (var i = 0; i < count; i++) {
    final PageContent page;
    final dict = all[i];
    if (dict == null) {
      damaged.add(i + 1);
      continue;
    }
    try {
      page = reader.read(dict);
      if (reader.hasNotes(dict)) notes.add(i + 1);
    } on PageTooLarge {
      throw PdfProblem('page ${i + 1} of the PDF holds too much');
    } on Exception {
      damaged.add(i + 1);
      continue;
    }
    final shown = [for (final g in page.glyphs) g.text, ...page.turned].join();
    if (shown.trim().isEmpty) {
      if (page.cut) {
        damaged.add(i + 1);
      } else if (page.covered && page.pictures < 0.5) {
        hidden.add(i + 1);
      } else if (page.hasPicture) {
        pictures.add(i + 1);
      }
      continue;
    }
    if (_garbled(shown)) {
      unreadable.add(i + 1);
      continue;
    }
    if (page.cut) cut.add(i + 1);
    final (:lines, :looseColumns, :drawn, :stacked, :downwards) = layOut(page);
    if (downwards) words.add(i + 1);
    if (stacked) several.add(i + 1);
    if (page.covered) covered.add(i + 1);
    if (page.maybeCovered) maybe.add(i + 1);
    if (page.turned.isNotEmpty) turned.add(i + 1);
    if (page.pictures > 0.1) large.add(i + 1);
    if (drawn) shapes.add(i + 1);
    if (looseColumns) loose.add(i + 1);
    folios[i + 1] = _folios(page, lines);
    pages.add((number: i + 1, lines: lines));
  }
  pages = _withoutFolios(pages, folios);
  if (pages.every((p) => p.lines.isEmpty)) {
    if (unreadable.isNotEmpty) {
      throw const PdfProblem(
        'the PDF does not say which characters its fonts show, so its text '
        'would be garbage (copying it from a PDF viewer gives garbage too)',
      );
    }
    if (damaged.isNotEmpty) {
      throw const PdfProblem('the pages of the PDF are damaged');
    }
    if (hidden.isNotEmpty) {
      throw const PdfProblem(
        'all text of the PDF is cut off, has a box drawn over it, or is '
        'not painted',
      );
    }
    throw const PdfProblem(
      'the PDF has no text, only pictures (a scan?); this tool cannot read '
      'text in pictures',
    );
  }
  String list(List<int> n) =>
      n.length == 1 ? 'page ${n[0]}' : 'pages ${_spans(n)}';
  return PdfText(
    title: _title(document, pages),
    pages: pages,
    notes: [
      if (pictures.isNotEmpty)
        '${list(pictures)}: left out, no text, only pictures (a scan?). Type '
            'what people need from there.',
      if (unreadable.isNotEmpty)
        '${list(unreadable)}: left out, the PDF does not say which '
            'characters its fonts show. Type what people need from there.',
      if (damaged.isNotEmpty) '${list(damaged)}: left out, damaged.',
      if (cut.isNotEmpty)
        '${list(cut)}: damaged, text may be missing: compare with the PDF.',
      if (hidden.isNotEmpty)
        '${list(hidden)}: left out, all text is cut off, has a box drawn '
            'over it, or is not painted.',
      if (maybe.isNotEmpty)
        '${list(maybe)}: something is drawn over text, and the tool cannot '
            'tell whether the text can still be seen: compare with the PDF.',
      if (covered.isNotEmpty)
        '${list(covered)}: text that is under a box or picture, cut off, or '
            'not painted was left out: compare with the PDF.',
      if (large.isNotEmpty)
        '${list(large)}: large pictures. Text in them is not read: type what '
            'people need from there.',
      if (notes.isNotEmpty)
        '${list(notes)}: notes, stamps, marks or filled-in fields on top '
            'of the page are not read: type what people need from there.',
      if (turned.isNotEmpty)
        '${list(turned)}: text on its side stands at the end of the page: '
            'move it to where it belongs.',
      if (several.isNotEmpty)
        '${list(several)}: table cells with several lines, shown with " / " '
            'between them. They can be one wrapped name or several rows: '
            'compare with the PDF.',
      if (words.isNotEmpty)
        '${list(words)}: table cells with one character in each line, read '
            'downwards as one word: compare with the PDF.',
      if (loose.isNotEmpty)
        '${list(loose)}: columns or a table without clear ruled lines. The tool '
            'cannot tell for sure what belongs to one row: compare each row '
            'with the PDF.',
      if (shapes.isNotEmpty)
        '${list(shapes)}: small drawings beside the text. They may stand '
            'for a character (①, a rare kanji in a name) that is now '
            'missing: compare with the PDF.',
    ],
  );
}

/// Page numbers as people write them: 1-3, 7.
String _spans(List<int> numbers) {
  final out = <String>[];
  for (var i = 0; i < numbers.length;) {
    var j = i;
    while (j + 1 < numbers.length && numbers[j + 1] == numbers[j] + 1) {
      j++;
    }
    out.add(i == j ? '${numbers[i]}' : '${numbers[i]}-${numbers[j]}');
    i = j + 1;
  }
  return out.join(', ');
}

/// Unpacks every compressed part of the file once, in small pieces that are
/// thrown away, and stops at the limits. Pictures are not counted: they are
/// never unpacked. It is a first look only and can be tricked: [unpack]
/// checks each part of a page again, and what both do not see (parts packed
/// twice or in another way, encrypted files) the memory limit stops.
void _checkUnpacked(Uint8List bytes, PdfLimits limits) {
  final file = latin1.decode(bytes);
  final mark = RegExp(r'(?<!end)stream(\r\n|\n|\r)');
  var total = 0;
  var from = 0;
  for (final m in mark.allMatches(file)) {
    if (m.start < from) continue;
    final end = file.indexOf('endstream', m.end);
    final object = file.lastIndexOf('obj', m.start);
    if (object >= from &&
        RegExp(
          r'/Subtype\s*/Image\b',
        ).hasMatch(file.substring(object, m.start))) {
      from = end < 0 ? m.end : end;
      continue;
    }
    final size = unpackedSize(
      Uint8List.sublistView(bytes, m.end, end < 0 ? bytes.length : end),
      max: limits.streamBytes,
    );
    if (size == null) continue;
    total += size;
    if (size > limits.streamBytes || total > limits.totalBytes) {
      throw const PdfProblem(
        'the PDF unpacks to far more than its size (it may be made to do '
        'harm)',
      );
    }
    from = end < 0 ? m.end : end;
  }
}

/// Whether the text of a page is not what people see: many characters
/// without a name, or mostly accented letters and signs, which is how
/// Japanese looks when its bytes are taken for Latin letters.
bool _garbled(String text) {
  var (all, lost, signs) = (0, 0, 0);
  for (final c in text.runes) {
    if (c == 0x20 || c == 0x3000) continue;
    all++;
    if (c == 0xfffd || c >= 0xe000 && c <= 0xf8ff) lost++;
    if (c >= 0xa1 && c <= 0x17f ||
        c == 0x192 ||
        c == 0x2c6 ||
        c == 0x2dc ||
        c >= 0x2018 && c <= 0x2022 ||
        c >= 0x2030 && c <= 0x203a ||
        c == 0x20ac ||
        c == 0x2122) {
      signs++;
    }
  }
  // A few lost ones stay in the draft as U+FFFD, and `build` names each.
  return lost > 0.1 * all && lost > 3 || signs > 0.3 * all && signs > 10;
}

final Set<int> _japanese = {for (final r in jis0208Rows) ...r.runes};

/// Whether many kanji in [lines] are ones Japanese computers did not even
/// have before Unicode: a font that names its characters wrongly names
/// random ones.
bool oddKanji(List<String> lines) {
  var (all, odd) = (0, 0);
  for (final l in lines) {
    for (final c in l.runes) {
      if (c < 0x3400 || c > 0x9fff) continue;
      all++;
      if (!_japanese.contains(c)) odd++;
    }
  }
  return all >= 20 && odd > 0.2 * all;
}

/// A number that stands alone in the top or bottom margin of a page, how
/// high, and the index of its line; [marked] as `- 3 -`.
typedef _Folio = ({int line, int number, double y, bool marked});

final _folio = RegExp(r'^([-‐－–ー]?)(?:[pP]\.?)?([0-9０-９]{1,3})([-‐－–ー]?)$');

List<_Folio> _folios(PageContent page, List<String> lines) {
  if (lines.isEmpty) return const [];
  final margin = 0.1 * (page.top - page.bottom);
  // The rows of characters in the margins, by height.
  final rows = <int, List<Glyph>>{};
  for (final g in page.glyphs) {
    if (g.y < page.bottom + margin || g.y > page.top - margin) {
      if (g.text.trim().isNotEmpty) (rows[g.y.round()] ??= []).add(g);
    }
  }
  final heights = <String, double>{
    for (final r in rows.values)
      (r..sort((a, b) => a.left.compareTo(b.left))).map((g) => g.text).join():
          r.first.y,
  };
  // Text on its side stands after the last line.
  final last = lines.length - 1 - page.turned.length;
  return [
    for (final i in {0, last})
      if (i >= 0)
        if (lines[i].replaceAll(' ', '') case final text)
          if ((_folio.firstMatch(text), heights[text]) case (
            final m?,
            final y?,
          ))
            (
              line: i,
              number: int.parse(
                String.fromCharCodes([
                  for (final c in m[2]!.codeUnits) c > 0xff ? c - 0xfee0 : c,
                ]),
              ),
              y: y,
              marked: m[1]!.isNotEmpty && m[3]!.isNotEmpty,
            ),
  ];
}

/// [pages] without their own numbers. A number alone can also be an
/// emergency number (119): it goes only when it is written as a page number,
/// or counts along at the same height on three pages in a row.
List<PdfPageText> _withoutFolios(
  List<PdfPageText> pages,
  Map<int, List<_Folio>> folios,
) {
  bool counts(int page, _Folio f) {
    bool at(int d) => (folios[page + d] ?? const []).any(
      (o) => o.number == f.number + d && (o.y - f.y).abs() < 3,
    );
    return at(-1) && at(1) || at(1) && at(2) || at(-1) && at(-2);
  }

  return [
    for (final p in pages)
      if ({
            for (final f in folios[p.number] ?? const <_Folio>[])
              if (f.marked || counts(p.number, f)) f.line,
          }
          case final gone)
        (
          number: p.number,
          lines: [
            for (final (i, l) in p.lines.indexed)
              if (!gone.contains(i)) l,
          ],
        ),
  ];
}

/// The title the PDF names, or its first line. Names a program made up
/// (a file name) are not titles.
String _title(CosDocument document, List<PdfPageText> pages) {
  var title = '';
  try {
    final info = document.resolve(document.trailer['Info']);
    final raw = info is CosDictionary ? document.resolve(info['Title']) : null;
    if (raw is CosString) title = _infoText(raw);
  } on Exception {
    // Not needed to read the rest.
  }
  title = tidy(title).replaceAll(RegExp(r'\s+'), ' ').trim();
  final made = RegExp(
    r'^Microsoft |^PowerPoint |^untitled|^無題|^スライド|^<[0-9a-f]+>$|'
    r'\.(docx?|xlsx?|pptx?|jtdc?|pdf|ai|indd|txt|dwg)$',
    caseSensitive: false,
  );
  if (title.isEmpty || title.contains(lostCharacter) || made.hasMatch(title)) {
    title = pages.firstWhere((p) => p.lines.isNotEmpty).lines.first;
  }
  final chars = title.runes;
  return chars.length <= 100
      ? title
      : '${String.fromCharCodes(chars.take(100))}…';
}

String _infoText(CosString raw) {
  final b = raw.bytes;
  final marked = b.length > 1 && (b[0] == 0xfe && b[1] == 0xff || b[0] == 0xef);
  if (marked || b.every((c) => c < 0x80)) return raw.text;
  // Older Japanese programs write Shift_JIS, against the format's rules.
  try {
    return decodeShiftJis(b);
  } on NotDecodable {
    return '';
  }
}
