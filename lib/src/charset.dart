import 'dart:convert';
import 'dart:typed_data';

import 'jis.dart';

// Which character set a page is in, and its bytes as text. The order is
// the browsers' (WHATWG): a byte order mark, the web server's charset, the
// page's own `<meta>`, else UTF-8. Where a browser would guess or show
// replacement characters, this refuses: a wrong character in the name of a
// shelter does harm.

/// Why the text of a page cannot be read.
class CharsetProblem implements Exception {
  const CharsetProblem(this.message);
  final String message;
}

enum _Charset {
  utf8('UTF-8'),
  shiftJis('Shift_JIS'),
  eucJp('EUC-JP');

  const _Charset(this.label);
  final String label;

  String decode(Uint8List bytes) => switch (this) {
    utf8 => _utf8(bytes),
    shiftJis => decodeShiftJis(bytes),
    eucJp => decodeEucJp(bytes),
  };
}

/// The names pages use: those of the WHATWG standard, and a few more that
/// can only mean one thing.
const _labels = {
  'utf-8': _Charset.utf8,
  'utf8': _Charset.utf8,
  'utf_8': _Charset.utf8,
  'unicode-1-1-utf-8': _Charset.utf8,
  'unicode11utf8': _Charset.utf8,
  'unicode20utf8': _Charset.utf8,
  'x-unicode20utf8': _Charset.utf8,
  'us-ascii': _Charset.utf8,
  'shift_jis': _Charset.shiftJis,
  'shift-jis': _Charset.shiftJis,
  'sjis': _Charset.shiftJis,
  'x-sjis': _Charset.shiftJis,
  'ms_kanji': _Charset.shiftJis,
  'ms932': _Charset.shiftJis,
  'windows-31j': _Charset.shiftJis,
  'csshiftjis': _Charset.shiftJis,
  'cp932': _Charset.shiftJis,
  'euc-jp': _Charset.eucJp,
  'x-euc-jp': _Charset.eucJp,
  'cseucpkdfmtjapanese': _Charset.eucJp,
  'euc_jp': _Charset.eucJp,
  'eucjp': _Charset.eucJp,
};

String _utf8(Uint8List bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException catch (e) {
    throw NotDecodable(e.offset ?? 0);
  }
}

/// [bytes] as text. [header] is the charset the web server sent, if any;
/// only [isHtml] pages can name one themselves. Throws [CharsetProblem]
/// rather than return text that may be wrong.
String decodePage(Uint8List bytes, {String? header, required bool isHtml}) {
  bool starts(List<int> mark) =>
      bytes.length >= mark.length &&
      mark.indexed.every((m) => bytes[m.$1] == m.$2);
  if (starts(const [0xff, 0xfe]) || starts(const [0xfe, 0xff])) {
    throw const CharsetProblem('the text is in UTF-16, which is not supported');
  }
  final bom = starts(const [0xef, 0xbb, 0xbf]);
  final sent = header?.trim() ?? '';
  final name = bom
      ? null
      : sent.isNotEmpty
      ? sent
      : isHtml
      ? declaredCharset(bytes)
      : null;
  final charset = name == null ? _Charset.utf8 : _labels[name.toLowerCase()];
  if (charset == null) {
    // The name is the page's own text: only what is safe to print.
    final shown = name!.replaceAll(RegExp(r'[^\x20-\x7e]'), '?');
    throw CharsetProblem(
      'the page is in the character set '
      '"${shown.length > 40 ? shown.substring(0, 40) : shown}", which is '
      'not supported',
    );
  }
  _refuseOtherText(bytes);

  final String text;
  try {
    text = charset.decode(bytes);
  } on NotDecodable catch (e) {
    final other = _looksLike(bytes, not: charset);
    final hint = other == null ? '' : ' (it looks like ${other.label})';
    if (name == null && !bom) {
      throw CharsetProblem(
        isHtml
            ? 'the text is not UTF-8, and the page does not name its character '
                  'set near its start$hint'
            : 'the text is not UTF-8$hint',
      );
    }
    final line = 1 + bytes.take(e.offset).where((b) => b == 0x0a).length;
    throw CharsetProblem(
      e.userDefined && other == null
          ? 'line $line has a character made for one organisation\'s own '
                'computers (gaiji); nobody else can tell which one it is'
          : 'the page should be in ${charset.label}, but line $line has bytes '
                'that are not ${charset.label}: it names the wrong character '
                'set or is damaged$hint',
    );
  }
  // Bytes can be valid in more than one character set. Text in Shift_JIS
  // or EUC-JP is practically never valid UTF-8, and text in Shift_JIS
  // practically never valid EUC-JP; the other way round it happens, and
  // reads as nonsense (縺ゅ＞, ､｢).
  if (charset != _Charset.utf8 && bytes.any((b) => b >= 0x80)) {
    for (final other in [
      _Charset.utf8,
      if (charset == _Charset.shiftJis) _Charset.eucJp,
    ]) {
      if (_decodes(other, bytes)) {
        throw CharsetProblem(
          'the page should be in ${charset.label}, but its text looks like '
          '${other.label}',
        );
      }
    }
  }
  return text;
}

bool _decodes(_Charset charset, Uint8List bytes) {
  try {
    charset.decode(bytes);
    return true;
  } on NotDecodable {
    return false;
  }
}

/// The character set that [bytes] fit, other than [not], or null: only for
/// messages. EUC-JP before Shift_JIS, as it is often valid Shift_JIS too,
/// but not the other way round.
_Charset? _looksLike(Uint8List bytes, {required _Charset not}) {
  for (final c in [_Charset.utf8, _Charset.eucJp, _Charset.shiftJis]) {
    if (c != not && _decodes(c, bytes)) return c;
  }
  return null;
}

/// Refuses text whose bytes are plain ASCII but mean something else, which
/// every decoder here would take: UTF-16 and ISO-2022-JP ("JIS").
void _refuseOtherText(Uint8List bytes) {
  for (final (i, b) in bytes.indexed) {
    if (b == 0) {
      throw const CharsetProblem(
        'this is not text the tool can read: maybe another kind of file, or '
        'text saved as UTF-16 ("Unicode")',
      );
    }
    if (b == 0x1b && i + 1 < bytes.length) {
      final next = bytes[i + 1];
      if (next == 0x24 || next == 0x28) {
        throw const CharsetProblem(
          'the text is in ISO-2022-JP, which is not supported',
        );
      }
    }
  }
}

/// How far into a page its charset is looked for. It should be in the
/// first 1024 bytes, but browsers also take a later one.
const _scanBytes = 64 << 10;

/// Tags whose content is not markup: a `<meta>` in it is only text.
const _rawText = {'script', 'style', 'title', 'textarea', 'noscript'};

final _tag = RegExp(r'</?([a-z][^\s/>]*)', caseSensitive: false);
final _attribute = RegExp(
  r'''[\s/]*([^\s/>=]+)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>"'][^\s>]*)))?''',
);
final _contentCharset = RegExp(
  r'''charset\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s;"']+))''',
  caseSensitive: false,
);
final _xmlEncoding = RegExp(
  r'''^<\?xml[^>]*\sencoding\s*=\s*["']([^"'>]+)["']''',
);

/// The charset an HTML page names near its start: in `<meta charset>` or
/// `<meta http-equiv="Content-Type">` (not in a comment, a script or
/// another tag's text), else in its XML declaration. Null when it names none.
String? declaredCharset(Uint8List bytes) {
  final head = latin1.decode(
    Uint8List.sublistView(bytes, 0, bytes.length.clamp(0, _scanBytes)),
  );
  return _metaCharset(head) ?? _xmlEncoding.firstMatch(head)?.group(1);
}

String? _metaCharset(String head) {
  final lower = head.toLowerCase();
  var i = 0;
  while ((i = head.indexOf('<', i)) >= 0) {
    if (head.startsWith('<!--', i)) {
      final end = head.indexOf('-->', i + 2);
      if (end < 0) return null;
      i = end + 3;
      continue;
    }
    final tag = _tag.matchAsPrefix(head, i);
    if (tag == null) {
      i++;
      continue;
    }
    i = tag.end;
    final attributes = <String, String>{};
    for (
      var a = _attribute.matchAsPrefix(head, i);
      a != null;
      a = _attribute.matchAsPrefix(head, i)
    ) {
      final value = a.group(2) ?? a.group(3) ?? a.group(4) ?? '';
      attributes.putIfAbsent(a.group(1)!.toLowerCase(), () => value);
      i = a.end;
    }
    final name = tag.group(0)!.toLowerCase().substring(1);
    if (_rawText.contains(name)) {
      i = lower.indexOf('</$name', i);
      if (i < 0) return null;
      continue;
    }
    if (name != 'meta') continue;
    var label = attributes['charset'];
    if (label == null &&
        attributes['http-equiv']?.toLowerCase() == 'content-type') {
      final m = _contentCharset.firstMatch(attributes['content'] ?? '');
      label = m?.group(1) ?? m?.group(2) ?? m?.group(3);
    }
    label = label?.trim() ?? '';
    if (label.isEmpty) continue;
    // A page whose <meta> can be read byte by byte is not in UTF-16: the
    // standard takes UTF-8.
    return label.toLowerCase().startsWith('utf-16') ? 'utf-8' : label;
  }
  return null;
}
