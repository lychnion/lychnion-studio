import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'charset.dart';
import 'pdf.dart';

/// At most this many bytes are read from a page.
const maxPageBytes = 5 << 20;

/// Why a page could not be read.
class PageError implements Exception {
  const PageError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// A page as text: an http(s) address, or a saved `.html`, `.txt` or `.pdf`
/// file. [pdf] has the text of a PDF by pages; its [text] is empty.
typedef Page = ({String text, bool isHtml, String url, PdfText? pdf});

/// Reads [source]: a saved file when one exists at that path, else an
/// http(s) address, within [timeout] in all. Only web pages and plain
/// text in UTF-8, Shift_JIS or EUC-JP, and PDFs (read within [pdfLimits],
/// after the [timeout] for getting them); others (other character sets,
/// scans) and text that does not fit its character set are refused with a
/// hint what to do instead.
Future<Page> readPage(
  String source, {
  Duration timeout = const Duration(seconds: 30),
  PdfLimits pdfLimits = const PdfLimits(),
}) async {
  final uri = Uri.tryParse(source);
  final web = uri != null && (uri.isScheme('http') || uri.isScheme('https'));
  if (!web) return _readFile(source, pdfLimits);
  final client = HttpClient()
    ..connectionTimeout = timeout
    ..userAgent = 'lychnion-studio';
  final Uint8List bytes;
  final ContentType? type;
  try {
    // One deadline for everything: a server sending a byte now and then
    // cannot hold the tool.
    (bytes, type) = await _fetch(client, uri, source).timeout(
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
  if (_kind(type) == 'application/pdf' || looksLikePdf(bytes)) {
    return _pdf(bytes, source, source, pdfLimits);
  }
  if (_kind(type) == _unnamed) {
    throw PageError('$source: not a web page or PDF ($_unnamed)');
  }
  final isHtml = _isHtml(type);
  return (
    text: _text(bytes, source, header: type?.charset, isHtml: isHtml),
    isHtml: isHtml,
    url: source,
    pdf: null,
  );
}

/// What some servers call every file they do not know, PDFs too.
const _unnamed = 'application/octet-stream';

String _kind(ContentType? type) =>
    type == null ? 'text/html' : '${type.primaryType}/${type.subType}';

bool _isHtml(ContentType? type) =>
    const {'text/html', 'application/xhtml+xml'}.contains(_kind(type));

/// The text of a PDF, or a [PageError] saying what to do.
Future<Page> _pdf(
  Uint8List bytes,
  String source,
  String url,
  PdfLimits limits,
) async {
  try {
    final pdf = await readPdf(bytes, limits: limits);
    return (text: '', isHtml: false, url: url, pdf: pdf);
  } on PdfProblem catch (e) {
    throw PageError(
      '$source: ${e.message}. Give another file, or type the text people '
      'need into a text file saved as UTF-8 (see docs/publishing.md).',
    );
  }
}

Future<Page> _readFile(String source, PdfLimits pdfLimits) async {
  final file = File(source);
  if (!file.existsSync()) {
    throw PageError('$source: no such file (or not an http(s) address)');
  }
  final lower = source.toLowerCase();
  final isHtml = lower.endsWith('.html') || lower.endsWith('.htm');
  final isPdf = lower.endsWith('.pdf');
  if (!isHtml && !isPdf && !lower.endsWith('.txt')) {
    throw PageError('$source: only .html, .htm, .txt and .pdf files');
  }
  try {
    if (file.lengthSync() > maxPageBytes) {
      throw PageError('$source: larger than ${maxPageBytes >> 20} MB');
    }
    final bytes = file.readAsBytesSync();
    final url = file.absolute.uri.toString();
    if (isPdf) return await _pdf(bytes, source, url, pdfLimits);
    return (
      text: _text(bytes, source, isHtml: isHtml, saved: true),
      isHtml: isHtml,
      url: url,
      pdf: null,
    );
  } on FileSystemException catch (e) {
    throw PageError('$source: ${e.osError?.message ?? e.message}');
  }
}

Future<(Uint8List, ContentType?)> _fetch(
  HttpClient client,
  Uri uri,
  String source,
) async {
  final req = await client.getUrl(uri);
  final res = await req.close();
  if (res.statusCode != 200) {
    // Not read: the client is closed right after.
    throw PageError('$source: HTTP ${res.statusCode}');
  }
  final type = res.headers.contentType;
  final kind = _kind(type);
  if (!_isHtml(type) &&
      !const {'text/plain', 'application/pdf', _unnamed}.contains(kind)) {
    throw PageError('$source: not a web page or PDF ($kind)');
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
  return (bytes.takeBytes(), type);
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
