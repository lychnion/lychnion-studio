import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

// Small PDFs for the tests, written by hand so that each is wrong or right
// in one known way.

/// A stream object with [data] and more dictionary [entries].
List<int> pdfStream(List<int> data, [String entries = '']) => [
  ...latin1.encode('<< /Length ${data.length} $entries >>\nstream\n'),
  ...data,
  ...latin1.encode('\nendstream'),
];

/// A PDF of [objects], numbered from 1; the first is the catalog.
Uint8List pdfFile(List<List<int>> objects, {String trailer = ''}) {
  final out = BytesBuilder()..add(latin1.encode('%PDF-1.7\n'));
  final at = <int>[];
  for (final (i, o) in objects.indexed) {
    at.add(out.length);
    out
      ..add(latin1.encode('${i + 1} 0 obj\n'))
      ..add(o)
      ..add(latin1.encode('\nendobj\n'));
  }
  final xref = out.length;
  out.add(
    latin1.encode(
      'xref\n0 ${objects.length + 1}\n0000000000 65535 f \n'
      '${at.map((a) => '${'$a'.padLeft(10, '0')} 00000 n \n').join()}'
      'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R $trailer >>\n'
      'startxref\n$xref\n%%EOF\n',
    ),
  );
  return out.takeBytes();
}

/// A Japanese font that is not in the file; its codes are UTF-16.
const mincho =
    '<< /Type /Font /Subtype /Type0 /BaseFont /Mincho '
    '/Encoding /UniJIS-UTF16-H /DescendantFonts [<< /Type /Font '
    '/Subtype /CIDFontType0 /BaseFont /Mincho /CIDSystemInfo '
    '<< /Registry (Adobe) /Ordering (Japan1) /Supplement 6 >> '
    '/W [1 [500 500] 3 94 500] >>] >>';

/// Pages with these [contents], and the fonts /F1 ([font]) and /F2.
/// [more] are objects from number 5 on.
Uint8List pdfPages(
  List<String> contents, {
  String font = mincho,
  String font2 = mincho,
  String resources = '',
  String catalog = '',
  List<List<int>> more = const [],
  String trailer = '',
}) {
  final first = 5 + more.length;
  return pdfFile([
    latin1.encode('<< /Type /Catalog /Pages 2 0 R $catalog >>'),
    latin1.encode(
      '<< /Type /Pages /Count ${contents.length} /Kids '
      '[${[for (var i = 0; i < contents.length; i++) '${first + i * 2} 0 R'].join(' ')}] '
      '/MediaBox [0 0 600 800] /Resources '
      '<< /Font << /F1 3 0 R /F2 4 0 R >> $resources >> >>',
    ),
    latin1.encode(font),
    latin1.encode(font2),
    ...more,
    for (final (i, c) in contents.indexed) ...[
      latin1.encode(
        '<< /Type /Page /Parent 2 0 R /Contents ${first + i * 2 + 1} 0 R >>',
      ),
      pdfStream(latin1.encode(c)),
    ],
  ], trailer: trailer);
}

/// [text] as the UTF-16 codes [mincho] takes.
String utf16Hex(String text) =>
    '<${text.codeUnits.map((c) => c.toRadixString(16).padLeft(4, '0')).join()}>';

/// Commands that show [text] with its start at [x], [y].
String at(num x, num y, String text, {num size = 10, String font = 'F1'}) =>
    'BT /$font $size Tf 1 0 0 1 $x $y Tm ${utf16Hex(text)} Tj ET\n';

/// Commands that draw a line.
String rule(num x0, num y0, num x1, num y1) => '$x0 $y0 m $x1 $y1 l S\n';

/// [size] zero bytes, packed [times] times.
List<int> zeros(int size, {int times = 1}) {
  final out = BytesBuilder();
  final pack = ZLibEncoder().startChunkedConversion(
    ByteConversionSink.withCallback(out.add),
  );
  final part = Uint8List(1 << 20);
  for (var i = 0; i < size; i += part.length) {
    pack.add(part);
  }
  pack.close();
  List<int> data = out.takeBytes();
  for (var i = 1; i < times; i++) {
    data = zlib.encode(data);
  }
  return data;
}
