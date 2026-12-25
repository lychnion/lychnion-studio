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

/// [url] without a user name or password in it.
String publicUrl(String url) {
  final u = Uri.tryParse(url);
  return u == null || u.userInfo.isEmpty
      ? url
      : u.replace(userInfo: '').toString();
}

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
  // For messages: they end up in logs and bug reports.
  final shown = publicUrl(source);
  final client = HttpClient()
    ..connectionTimeout = timeout
    ..userAgent = 'lychnion-studio';
  final Uint8List bytes;
  final ContentType? type;
  try {
    // One deadline for everything: a server sending a byte now and then
    // cannot hold the tool.
    (bytes, type) = await _fetch(client, uri, shown).timeout(
      timeout,
      onTimeout: () =>
          throw PageError('$shown: not read within ${timeout.inSeconds} s'),
    );
  } on SocketException catch (e) {
    throw PageError('$shown: ${e.message}');
  } on HttpException catch (e) {
    throw PageError('$shown: ${e.message}');
  } on ArgumentError {
    // An address without a host, here or in a redirect.
    throw PageError('$shown: not the address of a web page');
  } finally {
    client.close(force: true);
  }
  if (_kind(type) == 'application/pdf' || looksLikePdf(bytes)) {
    return _pdf(bytes, shown, source, pdfLimits);
  }
  if (_kind(type) == _unnamed) {
    throw PageError('$shown: not a web page or PDF ($_unnamed)');
  }
  final isHtml = _isHtml(type);
  return (
    text: _text(bytes, shown, header: type?.charset, isHtml: isHtml),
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

/// At most this many redirects are followed (as `dart:io` does).
const _maxRedirects = 5;

/// The answer to a GET for [uri], after its redirects. They are followed
/// here and not by [HttpClient], which would also go from https to http,
/// where anyone on the way can change the page.
Future<HttpClientResponse> _get(
  HttpClient client,
  Uri uri,
  String source,
) async {
  var at = uri;
  for (var n = 0; ; n++) {
    final req = await client.getUrl(at)
      ..followRedirects = false;
    final res = await req.close();
    if (!res.isRedirect) return res;
    if (n == _maxRedirects) {
      throw PageError('$source: more than $_maxRedirects redirects');
    }
    final location = res.headers.value(HttpHeaders.locationHeader);
    final ref = location == null ? null : Uri.tryParse(location);
    if (ref == null) {
      throw PageError('$source: redirected without a usable address');
    }
    var next = at.resolveUri(ref);
    if (!next.isScheme('http') && !next.isScheme('https') ||
        next.host.isEmpty) {
      throw PageError(
        '$source: redirected to an address that is not a web page',
      );
    }
    if (at.isScheme('https') && !next.isScheme('https')) {
      throw PageError(
        '$source: redirected from https to http '
        '(${publicUrl('$next')}), where anyone on the way can change '
        'the page. Give the https address of the page itself, or save the '
        'page in the browser and give the file.',
      );
    }
    // The name and password in the address stay valid on the same server.
    if (next.userInfo.isEmpty &&
        at.userInfo.isNotEmpty &&
        next.origin == at.origin) {
      next = next.replace(userInfo: at.userInfo);
    }
    // Its text is not needed: not read, however long it is.
    res.listen(null, onError: (_) {}).cancel().ignore();
    at = next;
  }
}

Future<(Uint8List, ContentType?)> _fetch(
  HttpClient client,
  Uri uri,
  String source,
) async {
  final res = await _get(client, uri, source);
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
