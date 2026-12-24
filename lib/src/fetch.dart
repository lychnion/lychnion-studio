import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'charset.dart';

/// At most this many bytes are read from a page.
const maxPageBytes = 5 << 20;

/// Why a page could not be read.
class PageError implements Exception {
  const PageError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// A page as text: an http(s) address, or a saved `.html` or `.txt` file.
typedef Page = ({String text, bool isHtml, String url});

/// Reads [source]: a saved file when one exists at that path, else an
/// http(s) address, within [timeout] in all. Only web pages and plain
/// text in UTF-8, Shift_JIS or EUC-JP; others (PDFs, other character sets)
/// and text that does not fit its character set are refused with a hint
/// what to do instead.
Future<Page> readPage(
  String source, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final uri = Uri.tryParse(source);
  final web = uri != null && (uri.isScheme('http') || uri.isScheme('https'));
  if (!web) return _readFile(source);
  final client = HttpClient()
    ..connectionTimeout = timeout
    ..userAgent = 'lychnion-studio';
  try {
    // One deadline for everything: a server sending a byte now and then
    // cannot hold the tool.
    return await _fetch(client, uri, source).timeout(
      timeout,
      onTimeout: () =>
          throw PageError('$source: not read within ${timeout.inSeconds} s'),
    );
  } on SocketException catch (e) {
    throw PageError('$source: ${e.message}');
  } on HttpException catch (e) {
    throw PageError('$source: ${e.message}');
  } on ArgumentError {
    // A redirect to something other than http(s), e.g. file:.
    throw PageError('$source: redirected to an address that is not a web page');
  } finally {
    client.close(force: true);
  }
}

Page _readFile(String source) {
  final file = File(source);
  if (!file.existsSync()) {
    throw PageError('$source: no such file (or not an http(s) address)');
  }
  final lower = source.toLowerCase();
  final isHtml = lower.endsWith('.html') || lower.endsWith('.htm');
  if (!isHtml && !lower.endsWith('.txt')) {
    throw PageError(
      '$source: only .html, .htm and .txt files (PDFs are not supported yet)',
    );
  }
  try {
    if (file.lengthSync() > maxPageBytes) {
      throw PageError('$source: larger than ${maxPageBytes >> 20} MB');
    }
    return (
      text: _text(file.readAsBytesSync(), source, isHtml: isHtml, saved: true),
      isHtml: isHtml,
      url: file.absolute.uri.toString(),
    );
  } on FileSystemException catch (e) {
    throw PageError('$source: ${e.osError?.message ?? e.message}');
  }
}

Future<Page> _fetch(HttpClient client, Uri uri, String source) async {
  final req = await client.getUrl(uri);
  final res = await req.close();
  if (res.statusCode != 200) {
    // Not read: the client is closed right after.
    throw PageError('$source: HTTP ${res.statusCode}');
  }
  final type = res.headers.contentType;
  final kind = type == null
      ? 'text/html'
      : '${type.primaryType}/${type.subType}';
  final isHtml = kind == 'text/html' || kind == 'application/xhtml+xml';
  if (!isHtml && kind != 'text/plain') {
    throw PageError(
      '$source: not a web page ($kind)'
      '${kind == 'application/pdf' ? '; PDFs are not supported yet' : ''}',
    );
  }
  if (res.contentLength > maxPageBytes) {
    throw PageError('$source: larger than ${maxPageBytes >> 20} MB');
  }
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in res) {
    bytes.add(chunk);
    if (bytes.length > maxPageBytes) {
      throw PageError('$source: larger than ${maxPageBytes >> 20} MB');
    }
  }
  final data = bytes.takeBytes();
  return (
    text: _text(data, source, header: type?.charset, isHtml: isHtml),
    isHtml: isHtml,
    url: source,
  );
}

/// [bytes] as text (see [decodePage]), or a [PageError] saying what to do.
String _text(
  Uint8List bytes,
  String source, {
  String? header,
  required bool isHtml,
  bool saved = false,
}) {
  try {
    return decodePage(bytes, header: header, isHtml: isHtml);
  } on CharsetProblem catch (e) {
    throw PageError(
      '$source: ${e.message}. '
      '${saved && !isHtml ? 'Open the file in a text editor, check that it '
                'reads right and save it again as UTF-8.' : 'Copy its text '
                'into a text file saved as UTF-8 (see docs/publishing.md) and '
                'give that file instead.'}',
    );
  }
}
