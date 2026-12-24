import 'dart:typed_data';

import 'jis_index.dart';

// Strict decoders for Shift_JIS and EUC-JP after the WHATWG Encoding
// Standard: Shift_JIS as Windows writes it (code page 932, with ①, ㈱, 髙).
// Unlike a browser they never put a replacement character: the first
// bytes that are not a character stop them.

/// Bytes at [offset] that are not a character.
class NotDecodable implements Exception {
  const NotDecodable(this.offset, {this.userDefined = false});
  final int offset;

  /// A character somebody defined for their own computers ("gaiji"): no
  /// one else can tell what it looks like.
  final bool userDefined;
}

/// The character at [pointer] of an index, or null.
int? _lookup(List<String> rows, int pointer) {
  final row = pointer ~/ 94;
  if (row >= rows.length || rows[row].isEmpty) return null;
  final c = rows[row].codeUnitAt(pointer % 94);
  return c == 0x2e ? null : c;
}

/// Half-width katakana: the bytes A1 to DF in both encodings.
bool _isKana(int b) => b >= 0xa1 && b <= 0xdf;
int _kana(int b) => 0xff61 - 0xa1 + b;

/// Decodes Shift_JIS (code page 932), or throws [NotDecodable].
String decodeShiftJis(Uint8List bytes) {
  // Never more characters than bytes, so the page size limit holds.
  final out = Uint16List(bytes.length);
  var n = 0;
  for (var i = 0; i < bytes.length; i++) {
    final b = bytes[i];
    if (b < 0x80) {
      out[n++] = b;
    } else if (_isKana(b)) {
      out[n++] = _kana(b);
    } else {
      final lead = b >= 0x81 && b <= 0x9f || b >= 0xe0 && b <= 0xfc;
      final t = i + 1 < bytes.length ? bytes[i + 1] : 0;
      if (!lead || t < 0x40 || t == 0x7f || t > 0xfc) throw NotDecodable(i);
      if (b >= 0xf0 && b <= 0xf9) throw NotDecodable(i, userDefined: true);
      final c = _lookup(
        jis0208Rows,
        (b - (b < 0xa0 ? 0x81 : 0xc1)) * 188 + t - (t < 0x7f ? 0x40 : 0x41),
      );
      if (c == null) throw NotDecodable(i);
      out[n++] = c;
      i++;
    }
  }
  return String.fromCharCodes(out, 0, n);
}

/// Decodes EUC-JP, or throws [NotDecodable].
String decodeEucJp(Uint8List bytes) {
  final out = Uint16List(bytes.length);
  var n = 0;
  int at(int i) => i < bytes.length ? bytes[i] : 0;
  bool high(int b) => b >= 0xa1 && b <= 0xfe;
  for (var i = 0; i < bytes.length; i++) {
    final b = bytes[i];
    if (b < 0x80) {
      out[n++] = b;
      continue;
    }
    int? c;
    var length = 2;
    if (b == 0x8e) {
      if (_isKana(at(i + 1))) c = _kana(at(i + 1));
    } else {
      // 8F: three bytes, from JIS X 0212.
      final three = b == 0x8f;
      if (three) length = 3;
      final (l, t) = three ? (at(i + 1), at(i + 2)) : (b, at(i + 1));
      if (high(l) && high(t)) {
        c = _lookup(
          three ? jis0212Rows : jis0208Rows,
          (l - 0xa1) * 94 + t - 0xa1,
        );
      }
    }
    if (c == null) throw NotDecodable(i);
    out[n++] = c;
    i += length - 1;
  }
  return String.fromCharCodes(out, 0, n);
}
