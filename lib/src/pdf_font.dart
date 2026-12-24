import 'dart:convert';
import 'dart:typed_data';

import 'package:pdf_cos/pdf_cos.dart';

import 'jis.dart';
import 'pdf_unpack.dart';
import 'radicals.dart';

// What the bytes of a PDF text mean. A PDF draws shapes; which characters
// they are is extra information that can be missing. Every shape whose
// character is not known becomes U+FFFD here, so that nothing is lost
// without a trace. The font files inside a PDF are never opened.

/// Stands for a character the PDF does not name.
const lostCharacter = '\ufffd';

/// One shape of a text: its characters, how far it moves the pen (1 = the
/// font size), and whether it is the one-byte space that word spacing
/// widens.
typedef Shape = ({String text, double width, bool space});

/// How the codes of a font with a predefined Japanese CMap are written.
enum _Cmap { shiftJis, macShiftJis, eucJp, jis, utf16 }

/// A font of a PDF, as far as reading its text needs it.
class PdfFont {
  PdfFont._(
    this._names,
    this._widths,
    this._width, {
    this._cmap,
    this._pairs = false,
    this.vertical = false,
  });

  /// Reads [font], a font dictionary of [cos].
  factory PdfFont(CosDocument cos, CosDictionary font) {
    final encoding = cos.resolve(font['Encoding']);
    final names = _toUnicode(cos, font['ToUnicode']);
    final base = switch (cos.resolve(font['BaseFont'])) {
      CosName(:final value) => value,
      _ => '',
    };
    final symbols = RegExp('symbol|dings', caseSensitive: false).hasMatch(base);
    names.updateAll((_, text) => tidy(text, symbols: symbols));
    final widths = <int, double>{};
    if (_name(cos.resolve(font['Subtype'])) == 'Type0') {
      final list = cos.resolve(font['DescendantFonts']);
      final cid = list is CosArray && list.length > 0
          ? cos.resolve(list[0])
          : null;
      if (cid is CosDictionary) _cidWidths(cos, cid['W'], widths);
      final usual = cid is CosDictionary ? cos.resolve(cid['DW']) : null;
      final wmode = encoding is CosStream
          ? cos.resolve(encoding.dictionary['WMode'])
          : null;
      final name = _name(encoding);
      // Codes of other lengths would be cut at the wrong places.
      if (_predefined(name) == null && !_twoBytes(cos, encoding)) {
        names.clear();
      }
      return PdfFont._(
        names,
        widths,
        usual is CosInteger || usual is CosReal ? _number(usual) / 1000 : 1,
        cmap: _predefined(name),
        pairs: true,
        vertical:
            name == 'V' ||
            name.endsWith('-V') ||
            wmode is CosInteger && wmode.value == 1,
      );
    }

    // A font with one byte per character. Its codes are only characters
    // when the PDF says so: many embedded fonts number their shapes freely.
    final descriptor = cos.resolve(font['FontDescriptor']);
    int flags = 0;
    var usual = 0.5;
    var embedded = false;
    if (descriptor is CosDictionary) {
      final f = cos.resolve(descriptor['Flags']);
      if (f is CosInteger) flags = f.value;
      final w = cos.resolve(descriptor['MissingWidth']);
      if (w is CosInteger && w.value > 0) usual = w.value / 1000;
      embedded = const [
        'FontFile',
        'FontFile2',
        'FontFile3',
      ].any((k) => cos.resolve(descriptor[k]) is CosStream);
    }
    final type = _name(cos.resolve(font['Subtype']));
    final standard = encoding is CosDictionary
        ? _name(cos.resolve(encoding['BaseEncoding']))
        : _name(encoding);
    final readable =
        type != 'Type3' &&
        !symbols &&
        (standard.isNotEmpty || !embedded || flags & 4 == 0);
    final differences = _differences(cos, encoding);
    final high = switch (standard) {
      'WinAnsiEncoding' => _windows,
      'MacRomanEncoding' => _macRoman,
      '' when type == 'TrueType' => _windows,
      _ => '',
    };
    for (var c = 0; c < 256; c++) {
      if (names.containsKey(c)) continue;
      final String text;
      if (differences[c] case final name?) {
        text = _glyphName(name);
      } else if (readable && c >= 0x20 && c < 0x7f) {
        text = String.fromCharCode(c);
      } else if (readable && c >= 0x80 && high.isNotEmpty) {
        text = high[c - 0x80];
      } else if (symbols && c == 0xb7) {
        text = '・';
      } else {
        text = '';
      }
      names[c] = text.isEmpty ? lostCharacter : tidy(text);
    }
    // Widths are in thousandths, except in fonts made of drawings.
    var unit = 0.001;
    final matrix = cos.resolve(font['FontMatrix']);
    if (type == 'Type3' && matrix is CosArray && matrix.length > 0) {
      unit = _number(cos.resolve(matrix[0])).abs();
    }
    final first = cos.resolve(font['FirstChar']);
    final list = cos.resolve(font['Widths']);
    if (list is CosArray) {
      for (final (i, w) in list.items.take(256).indexed) {
        widths[(first is CosInteger ? first.value : 0) + i] =
            _number(cos.resolve(w)) * unit;
      }
    }
    return PdfFont._(names, widths, usual);
  }

  /// The characters of codes, and widths by code (by the number of the
  /// shape in fonts with a predefined CMap).
  final Map<int, String> _names;
  final Map<int, double> _widths;

  /// The width of the others.
  final double _width;

  final _Cmap? _cmap;

  /// Codes are two bytes long.
  final bool _pairs;

  /// Text runs from top to bottom.
  final bool vertical;

  /// The shapes that [bytes] show.
  Iterable<Shape> shapes(Uint8List bytes) sync* {
    if (_cmap case final cmap?) {
      yield* _predefinedShapes(cmap, bytes);
      return;
    }
    final step = _pairs ? 2 : 1;
    for (var i = 0; i + step <= bytes.length; i += step) {
      final code = _pairs ? bytes[i] << 8 | bytes[i + 1] : bytes[i];
      yield (
        text: _names[code] ?? lostCharacter,
        width: _widths[code] ?? _width,
        space: !_pairs && code == 0x20,
      );
    }
    if (bytes.length % step != 0) {
      yield (text: lostCharacter, width: _width, space: false);
    }
  }

  Iterable<Shape> _predefinedShapes(_Cmap cmap, Uint8List bytes) sync* {
    for (var i = 0; i < bytes.length;) {
      final b = bytes[i];
      final two = switch (cmap) {
        _Cmap.utf16 || _Cmap.jis => true,
        _Cmap.eucJp => b >= 0x80,
        _ => b >= 0x81 && b <= 0x9f || b >= 0xe0 && b <= 0xfc,
      };
      final n = cmap == _Cmap.eucJp && b == 0x8f
          ? 3
          : cmap == _Cmap.utf16 && b >= 0xd8 && b <= 0xdb
          ? 4
          : two
          ? 2
          : 1;
      final end = i + n > bytes.length ? bytes.length : i + n;
      final text = _character(cmap, Uint8List.sublistView(bytes, i, end));
      yield (
        text: tidy(text ?? lostCharacter),
        width: _predefinedWidth(cmap, text),
        space: n == 1 && b == 0x20,
      );
      i = end;
    }
  }

  static String? _character(_Cmap cmap, Uint8List b) {
    try {
      switch (cmap) {
        case _Cmap.utf16:
          if (b.length.isOdd) return null;
          return String.fromCharCodes([
            for (var i = 0; i < b.length; i += 2) b[i] << 8 | b[i + 1],
          ]);
        case _Cmap.jis:
          return b.length < 2
              ? null
              : decodeEucJp(Uint8List.fromList([for (final c in b) c | 0x80]));
        case _Cmap.eucJp:
          return decodeEucJp(b);
        case _Cmap.macShiftJis
            when b[0] >= 0x85 && b[0] <= 0x87 || b[0] >= 0xeb && b.length > 1:
          // Other characters there than on Windows.
          return null;
        case _Cmap.shiftJis || _Cmap.macShiftJis:
          return decodeShiftJis(b);
      }
    } on NotDecodable {
      return null;
    }
  }

  /// Widths are listed by the number of the shape in Adobe's Japanese
  /// collection. Only the narrow ones differ from the font's usual width:
  /// Latin letters are 1-95 or 231-325, narrow kana 327-389.
  double _predefinedWidth(_Cmap cmap, String? text) {
    if (text == null || text.length != 1) return _width;
    final c = text.codeUnitAt(0);
    int? shape;
    if (c >= 0x20 && c < 0x7f) {
      // 90ms-RKSJ and the EUC and JIS ones use the fixed-width letters.
      shape = c - 0x20 + (_fixedWidth ? 231 : 1);
    } else if (c >= 0xff61 && c <= 0xff9f) {
      shape = c - 0xff61 + 327;
    }
    return _widths[shape] ?? _width;
  }

  late final bool _fixedWidth = switch (_cmap) {
    _Cmap.eucJp || _Cmap.jis => true,
    _Cmap.shiftJis => _widths.containsKey(231),
    _ => false,
  };
}

/// The predefined CMap called [name], or null for others.
_Cmap? _predefined(String name) {
  if (name.startsWith('90ms')) return _Cmap.shiftJis;
  if (name.contains('RKSJ')) return _Cmap.macShiftJis;
  if (name == 'EUC-H' || name == 'EUC-V') return _Cmap.eucJp;
  if (name == 'H' || name == 'V') return _Cmap.jis;
  // Text in these is already Unicode, in any language.
  if (name.startsWith('Uni') &&
      (name.contains('UCS2') || name.contains('UTF16'))) {
    return _Cmap.utf16;
  }
  return null;
}

String _name(CosObject? o) => o is CosName ? o.value : '';

double _number(CosObject? o) => switch (o) {
  CosInteger(:final value) => value.toDouble(),
  CosReal(:final value) => value,
  _ => 0,
};

/// Whether all codes of [encoding], a CMap or the name of one, have two
/// bytes.
bool _twoBytes(CosDocument cos, CosObject encoding) {
  final name = _name(encoding);
  if (name.startsWith('Identity') || name.contains(RegExp('UCS2|UTF16'))) {
    return true;
  }
  if (encoding is! CosStream) return false;
  final text = latin1.decode(unpack(cos, encoding));
  final ranges = [
    for (final m in RegExp(
      r'begincodespacerange(.*?)endcodespacerange',
      dotAll: true,
    ).allMatches(text))
      ...RegExp(r'<([^>]*)>').allMatches(m[1]!).map((c) => c[1]!),
  ];
  return ranges.isNotEmpty &&
      ranges.every((c) => c.replaceAll(RegExp(r'\s'), '').length == 4);
}

/// The widths of a font with two-byte codes: `7 [500 600]` from 7 on, or
/// `7 9 500` from 7 to 9.
void _cidWidths(CosDocument cos, CosObject? w, Map<int, double> out) {
  final list = cos.resolve(w);
  if (list is! CosArray) return;
  for (var i = 0; i + 1 < list.length;) {
    final first = cos.resolve(list[i]);
    final second = cos.resolve(list[i + 1]);
    if (first is! CosInteger) return;
    if (second is CosArray) {
      for (final (k, v) in second.items.indexed) {
        out[first.value + k] = _number(cos.resolve(v)) / 1000;
      }
      i += 2;
    } else if (second is CosInteger && i + 2 < list.length) {
      final width = _number(cos.resolve(list[i + 2])) / 1000;
      final last = second.value > 0xffff ? 0xffff : second.value;
      for (var c = first.value; c >= 0 && c <= last; c++) {
        out[c] = width;
      }
      i += 3;
    } else {
      return;
    }
  }
}

/// The characters a font's /ToUnicode table gives to its codes. Codes have
/// at most two bytes here, so the table cannot grow without end.
Map<int, String> _toUnicode(CosDocument cos, CosObject? table) {
  final out = <int, String>{};
  final stream = cos.resolve(table);
  if (stream is! CosStream) return out;
  final parser = CosParser(unpack(cos, stream));
  int code(Uint8List b) => b.length > 4 ? -1 : b.fold(0, (n, c) => n << 8 | c);
  String text(Uint8List b, [int add = 0]) {
    if (b.length == 1) return String.fromCharCode(b[0] + add);
    final units = [
      for (var i = 0; i + 1 < b.length; i += 2) b[i] << 8 | b[i + 1],
    ];
    if (units.isNotEmpty) units.last = (units.last + add) & 0xffff;
    return String.fromCharCodes(units);
  }

  void put(int code, String text) {
    // A shape without characters, or with the character 0, has no name.
    if (code >= 0 && code <= 0xffff && text.codeUnits.any((c) => c != 0)) {
      out[code] = text;
    }
  }

  try {
    var ranges = false;
    var chars = false;
    while (true) {
      final t = parser.nextToken();
      if (t.type == CosTokenType.eof) break;
      if (t.type == CosTokenType.keyword) {
        chars = t.isKeyword('beginbfchar');
        ranges = t.isKeyword('beginbfrange');
        continue;
      }
      if (t.type != CosTokenType.hexString || !chars && !ranges) continue;
      final first = code(t.bytesValue);
      if (chars) {
        final to = parser.nextToken();
        if (to.type == CosTokenType.hexString) put(first, text(to.bytesValue));
        continue;
      }
      final end = parser.nextToken();
      if (end.type != CosTokenType.hexString) continue;
      final last = code(end.bytesValue).clamp(-1, 0xffff);
      if (parser.peekToken().type == CosTokenType.arrayOpen) {
        final list = parser.parseObject();
        if (list is! CosArray) continue;
        for (final (i, v) in list.items.indexed) {
          if (first + i > last) break;
          if (v is CosString) put(first + i, text(v.bytes));
        }
      } else {
        final to = parser.nextToken();
        if (to.type != CosTokenType.hexString) continue;
        for (var c = first; c >= 0 && c <= last; c++) {
          put(c, text(to.bytesValue, c - first));
        }
      }
    }
  } on CosParseException {
    // What came before the damage is right; the other codes stay lost.
  }
  return out;
}

/// The glyph names an encoding gives to codes (/Differences).
Map<int, String> _differences(CosDocument cos, CosObject encoding) {
  final list = encoding is CosDictionary
      ? cos.resolve(encoding['Differences'])
      : null;
  final out = <int, String>{};
  if (list is! CosArray) return out;
  var code = 0;
  for (final item in list.items) {
    final v = cos.resolve(item);
    if (v is CosInteger) code = v.value;
    if (v is CosName) out[code++] = v.value;
  }
  return out;
}

final _uniName = RegExp(r'^(?:uni|u)([0-9A-F]{4,6})$');

/// The character a glyph name stands for, or '' (`g12`, `.notdef`).
String _glyphName(String name) {
  final base = name.indexOf('.') > 0
      ? name.substring(0, name.indexOf('.'))
      : name;
  if (_glyphNames[base] case final c?) return c;
  if (base.length == 1 && RegExp('[A-Za-z]').hasMatch(base)) return base;
  final hex = _uniName.firstMatch(base)?.group(1);
  final c = hex == null ? null : int.parse(hex, radix: 16);
  return c == null || c > 0x10ffff ? '' : String.fromCharCode(c);
}

/// Adobe's names for the characters other than plain letters, in the order
/// of [_namedCharacters].
const _nameList =
    'Euro trademark dagger daggerdbl '
    'space exclam quotedbl numbersign dollar percent ampersand quotesingle '
    'parenleft parenright asterisk plus comma hyphen period slash zero one '
    'two three four five six seven eight nine colon semicolon less equal '
    'greater question at bracketleft backslash bracketright asciicircum '
    'underscore grave braceleft bar braceright asciitilde '
    'quoteleft quoteright quotedblleft quotedblright endash emdash bullet '
    'ellipsis fi fl minus nbspace exclamdown cent sterling currency yen '
    'brokenbar section dieresis copyright ordfeminine guillemotleft '
    'logicalnot registered macron degree plusminus acute mu paragraph '
    'periodcentered cedilla ordmasculine guillemotright onequarter onehalf '
    'threequarters questiondown Agrave Aacute Acircumflex Atilde Adieresis '
    'Aring AE Ccedilla Egrave Eacute Ecircumflex Edieresis Igrave Iacute '
    'Icircumflex Idieresis Eth Ntilde Ograve Oacute Ocircumflex Otilde '
    'Odieresis multiply Oslash Ugrave Uacute Ucircumflex Udieresis Yacute '
    'Thorn germandbls agrave aacute acircumflex atilde adieresis aring ae '
    'ccedilla egrave eacute ecircumflex edieresis igrave iacute icircumflex '
    'idieresis eth ntilde ograve oacute ocircumflex otilde odieresis divide '
    'oslash ugrave uacute ucircumflex udieresis yacute thorn ydieresis';
const _namedCharacters =
    '€™†‡ !"#\$%&\'()*+,-./0123456789:;<=>?@[\\]^_`{|}~‘’“”–—•…ﬁﬂ−'
    '\u00a0¡¢£¤¥¦§¨©ª«¬®¯°±´µ¶·¸º»¼½¾¿ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖ×ØÙÚÛÜÝÞß'
    'àáâãäåæçèéêëìíîïðñòóôõö÷øùúûüýþÿ';
final Map<String, String> _glyphNames = Map.fromIterables(
  _nameList.split(' '),
  _namedCharacters.split(''),
);

/// The codes from 80 on in the two usual encodings of Latin letters; those
/// without a character are U+FFFD.
final _windows =
    '€\ufffd‚ƒ„…†‡ˆ‰Š‹Œ\ufffdŽ\ufffd\ufffd‘’“”•–—˜™š›œ\ufffdžŸ'
    '${latin1.decode([for (var c = 0xa0; c <= 0xff; c++) c])}';
const _macRoman =
    'ÄÅÇÉÑÖÜáàâäãåçéèêëíìîïñóòôöõúùûü†°¢£§•¶ß®©™´¨≠ÆØ∞±≤≥¥µ∂∑∏π∫ªºΩæø'
    '¿¡¬√ƒ≈∆«»…\u00a0ÀÃÕŒœ–—“”‘’÷◊ÿŸ⁄\ufffd‹›ﬁﬂ‡·‚„‰ÂÊÁËÈÍÎÏÌÓÔ\ufffdÒÚÛÙıˆ˜¯'
    '˘˙˚¸˝˛ˇ';

/// List marks in the symbol fonts of Windows (Symbol, Wingdings), which
/// PDFs name with private-use characters. Others stay lost: a ✓ or a ✕ can
/// carry the meaning of a table.
const _bullets = {
  0xf0b7, 0xf06c, 0xf06e, 0xf0a7, 0xf076, 0xf0d8, 0xf075, 0xf071, //
};

/// [text] with radicals as ordinary characters, list marks as ・, and
/// control characters as [lostCharacter]: a font that names those names
/// its characters wrongly.
String tidy(String text, {bool symbols = false}) {
  var same = true;
  final out = StringBuffer();
  for (final c in text.runes) {
    final n = switch (c) {
      0x09 || 0x0a || 0x0d || 0xa0 => 0x20,
      < 0x20 || >= 0x7f && < 0xa0 => 0xfffd,
      _ when symbols && _bullets.contains(c) => 0x30fb,
      _ => radicals[c] ?? c,
    };
    if (n != c) same = false;
    out.writeCharCode(n);
  }
  return same ? text : '$out';
}
