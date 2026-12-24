import 'dart:convert';

import 'extract.dart';
import 'fetch.dart';
import 'pdf.dart';
import 'package:lychnion_guide/lychnion_guide.dart';

// A draft guide: what `draft` writes and `build` reads, in the shape of
// lychnion-data's package manifests (packages/<id>.json) plus the
// passages themselves. People review and edit it before it is built.

/// The draft format this tool writes and reads.
const draftFormat = 1;

/// Ids end up in file names: letters, digits, `.`, `_` and `-`, not
/// starting with a dot. 121 characters, so that `<id>.sqlite` fits the 128
/// of a file name in a signed record.
final _id = RegExp(r'^[A-Za-z0-9_-][A-Za-z0-9._-]{0,120}$');

/// Windows device names, also with an ending (`NUL`, `con.kobe`): Windows
/// opens the device instead of a file.
final _windowsDevice = RegExp(
  r'^(con|prn|aux|nul|com[0-9]|lpt[0-9])(\.|$)',
  caseSensitive: false,
);

/// What is wrong with [id], or null. The app's rule for signed records
/// (lychnion_format, `_safeName`): the same file on every system. The app
/// may still refuse an id that is taken on that computer.
String? _idProblem(String id) {
  if (!_id.hasMatch(id)) {
    return 'letters, digits, . _ - (at most 121, not starting with a dot)';
  }
  if (id.endsWith('.')) return 'must not end with a dot';
  if (_windowsDevice.hasMatch(id)) {
    return 'must not start with "${id.split('.').first}", a name Windows '
        'keeps for itself';
  }
  return null;
}

/// Dotted numbers, e.g. 2026.11.18 (versions only go up).
final _version = RegExp(r'^\d{1,9}(\.\d{1,9}){0,3}$');

/// Today as a version, e.g. 2026.11.18.
String todayVersion([DateTime? now]) {
  final d = now ?? DateTime.now();
  return '${d.year}.${d.month}.${d.day}';
}

/// The notice shown before people rely on the guide, per language. The
/// publisher should check it says what the guide is not for. Emergency
/// numbers only for Japan (119, 110); elsewhere the publisher adds its own.
Map<String, List<String>> defaultNotice(
  String publisher, {
  String region = 'JP',
}) {
  final japan = region == 'JP' || region.startsWith('JP-');
  return {
    'ja': [
      'この情報は$publisherが公開したものです。最新の情報は$publisherの発表を確認してください。',
      if (japan) '緊急のときは119番・110番に電話してください。',
    ],
    'en': [
      'Published by $publisher. Check $publisher\'s own announcements for the '
          'latest information.',
      if (japan) 'In an emergency, call 119 (fire, ambulance) or 110 (police).',
    ],
  };
}

/// [url] without a user name or password in it.
String _publicUrl(String url) {
  final u = Uri.tryParse(url);
  return u == null || u.userInfo.isEmpty
      ? url
      : u.replace(userInfo: '').toString();
}

/// Fetches [sources] (addresses or saved files) and makes a draft guide
/// from them: one source per page, its passages in order. A saved file's
/// address is left empty: the publisher fills in the page's web address.
/// The passages of a PDF have its page number as their heading. [onNote] is
/// told what the publisher should compare with the PDF.
Future<Map<String, Object?>> makeDraft({
  required String id,
  required String publisher,
  required List<String> sources,
  String language = 'ja',
  String region = 'JP',
  String? version,
  Future<Page> Function(String source) read = readPage,
  void Function(String note)? onNote,
}) async {
  if (_idProblem(id) case final p?) {
    throw FormatException('not a valid id: $id ($p)');
  }
  if (!languageCode.hasMatch(language)) {
    throw FormatException('not a language code (e.g. ja): $language');
  }
  if (!regionCode.hasMatch(region)) {
    throw FormatException('not a region code (e.g. JP or JP-28): $region');
  }
  if (publisher.trim().isEmpty) throw const FormatException('no publisher');
  final srcs = <Map<String, Object?>>[];
  final rows = <Map<String, Object?>>[];
  for (final (i, s) in sources.indexed) {
    final page = await read(s);
    // Unique beyond this guide: the app merges the sources of all guides.
    final sid = '$id/s${i + 1}';
    final pdf = page.pdf;
    final PageText text = pdf != null
        ? PageText(pdf.title, '')
        : page.isHtml
        ? pageText(page.text)
        : PageText('', page.text);
    final web =
        page.url.startsWith('http://') || page.url.startsWith('https://');
    srcs.add({
      'id': sid,
      'title': text.title,
      'publisher': publisher,
      'url': web ? _publicUrl(page.url) : '',
      // The publisher's own pages: no licence question, they decide.
      'licence': '© $publisher',
      'attribution': publisher,
    });
    final found = pdf == null
        ? passages(cleanLines(text.text))
        : _pdfPassages(pdf, s, language, onNote ?? (_) {});
    for (final p in found) {
      rows.add({'source': sid, 'heading': p.heading, 'text': p.text});
    }
  }
  final notice = defaultNotice(publisher, region: region);
  return {
    'draft': draftFormat,
    'id': id,
    'version': version ?? todayVersion(),
    'language': language,
    'region': region,
    'title': publisher,
    'name': {language: publisher},
    'notice': {language: notice[language] ?? notice['en']!},
    'sources': srcs,
    'passages': rows,
  };
}

/// The passages of a PDF, each under the number of its page. Nothing is
/// dropped for being short: it can be the last row of a table.
List<Passage> _pdfPassages(
  PdfText pdf,
  String source,
  String language,
  void Function(String) note,
) {
  final out = <Passage>[];
  final odd = <int>[];
  for (final page in pdf.pages) {
    if (language == 'ja' && oddKanji(page.lines)) {
      odd.add(page.number);
      continue;
    }
    final heading = language == 'ja'
        ? '${page.number}ページ'
        : 'Page ${page.number}';
    final lines = [
      // Text that looks like the mark of a heading is only text here. The
      // sign itself stays: it can belong to a number (#7119).
      for (final l in cleanLines(page.lines.join('\n')))
        l.startsWith(headingMark) ? l.replaceFirst('# ', '#') : l,
    ];
    out.addAll(passages(['$headingMark$heading', ...lines], minChars: 1));
  }
  if (odd.isNotEmpty && out.isEmpty) {
    throw PageError(
      '$source: the text of the PDF is full of characters that Japanese does '
      'not use: the PDF names its characters wrongly, or it is not in '
      'Japanese (then say so with --language)',
    );
  }
  for (final n in pdf.notes) {
    note('$source: $n');
  }
  if (odd.isNotEmpty) {
    note(
      '$source: page ${odd.join(', ')}: left out, full of characters that '
      'Japanese does not use. Type what people need from there.',
    );
  }
  return out;
}

/// The draft as text: indented JSON, Japanese as it is.
String draftJson(Map<String, Object?> draft) =>
    '${const JsonEncoder.withIndent('  ').convert(draft)}\n';

/// Private-use characters: gaiji and icon fonts. Without their font nobody
/// can tell what they show.
bool _privateUse(int c) =>
    c >= 0xe000 && c <= 0xf8ff ||
    c >= 0xf0000 && c <= 0xffffd ||
    c >= 0x100000 && c <= 0x10fffd;

/// The texts in [draft] with a character people cannot read: U+FFFD, which
/// stands for one that was lost, half a character, the sign for a picture,
/// or a private-use character. Each with
/// where it is, the first place and what to do. A wrong character in the
/// name of a shelter does harm, so [draftProblems] has these too.
List<String> lostCharacters(Object? draft) {
  final out = <String>[];
  void look(String where, Object? v) {
    if (v is Map) {
      for (final MapEntry(:key, :value) in v.entries) {
        final k = where.isEmpty ? '$key' : '$where.$key';
        look('$where (a key)'.trim(), key);
        look(k, value);
      }
    } else if (v is List) {
      for (final (i, e) in v.indexed) {
        look('$where[$i]', e);
      }
    } else if (v is String) {
      if (_lostPlace(v) case final place?) {
        out.add(
          '$where: a character is lost or only shows with a special font, '
          'at "$place": type it by hand, or delete it if it is only an icon',
        );
      }
    }
  }

  look('', draft);
  return out;
}

/// The first lost character in [text] as `[U+FFFD]`, with the text around
/// it, or null when there is none.
String? _lostPlace(String text) {
  bool lost(int c) =>
      c == 0xfffd ||
      // What stands for a picture in copied text.
      c == 0xfffc ||
      // Half of a character, from a text cut in its middle: the guide's
      // database would store it as U+FFFD.
      c >= 0xd800 && c <= 0xdfff ||
      _privateUse(c);
  final chars = text.runes.toList();
  final at = chars.indexWhere(lost);
  if (at < 0) return null;
  final from = at < 12 ? 0 : at - 12;
  final to = (at + 13).clamp(0, chars.length);
  final out = StringBuffer(from > 0 ? '…' : '');
  for (final c in chars.sublist(from, to)) {
    if (lost(c)) {
      out.write('[U+${c.toRadixString(16).toUpperCase()}]');
    } else {
      // Control characters could change what a terminal shows.
      out.writeCharCode(c < 0x20 || c >= 0x7f && c < 0xa0 ? 0x20 : c);
    }
  }
  if (to < chars.length) out.write('…');
  return '$out';
}

/// What is wrong with [draft] for building, or empty when nothing is.
/// Checks everything the app needs to open the guide.
List<String> draftProblems(Object? draft) {
  if (draft is! Map) return ['not a JSON object'];
  final p = <String>[];
  String? text(String k) => draft[k] is String ? draft[k] as String : null;
  if (draft['draft'] != draftFormat) p.add('draft: must be $draftFormat');
  if (_idProblem(text('id') ?? '') case final why?) p.add('id: $why');
  if (!_version.hasMatch(text('version') ?? '')) {
    p.add('version: dotted numbers, e.g. 2026.11.18 (or 2026.11.18.1)');
  }
  final lang = text('language') ?? '';
  if (!languageCode.hasMatch(lang)) p.add('language: e.g. ja');
  if (draft['region'] != null && !regionCode.hasMatch(text('region') ?? '')) {
    p.add('region: e.g. JP or JP-28 (upper case)');
  }
  if ((text('title') ?? '').trim().isEmpty) {
    p.add('title: what the guide is called');
  }
  for (final (k, shape) in [
    ('name', nameShape),
    ('notice', noticeShape),
    ('suggestions', suggestionsShape),
    ('synonyms', synonymsShape),
  ]) {
    if (draft[k] == null) continue;
    if (shape(draft[k]) case final want?) p.add('$k: $want');
  }
  for (final k in ['icon', 'area', 'note', 'translation']) {
    if (draft[k] != null && draft[k] is! String) p.add('$k: text');
  }
  if (draft['gaps'] != null && draft['gaps'] is! List) p.add('gaps: a list');
  final notice = draft['notice'];
  if (notice is! Map ||
      notice[lang] is! List ||
      (notice[lang] as List).every((l) => l is! String || l.trim().isEmpty)) {
    p.add('notice: at least one line in "$lang" (what the guide is not for)');
  }
  final ids = <String>{};
  final sources = draft['sources'];
  if (sources is! List || sources.isEmpty) {
    p.add('sources: at least one');
  } else {
    for (final (i, s) in sources.indexed) {
      if (s is! Map || s['id'] is! String || (s['id'] as String).isEmpty) {
        p.add('sources[$i]: needs an id');
        continue;
      }
      if (!ids.add(s['id'] as String)) p.add('sources[$i]: id used twice');
      // The app shows these with every answer from the source.
      for (final k in ['title', 'publisher', 'licence', 'attribution']) {
        if (s[k] is! String || (s[k] as String).trim().isEmpty) {
          p.add('sources[$i].$k: needed');
        }
      }
      final url = s['url'];
      if (url is! String ||
          !(url.startsWith('https://') || url.startsWith('http://'))) {
        p.add('sources[$i].url: the page\'s web address (https://…)');
      }
      if (s['licence_url'] != null && s['licence_url'] is! String) {
        p.add('sources[$i].licence_url: text');
      }
      if (s['region'] != null &&
          !(s['region'] is String &&
              regionCode.hasMatch(s['region'] as String))) {
        p.add('sources[$i].region: e.g. JP or JP-28');
      }
    }
  }
  final rows = draft['passages'];
  if (rows is! List || rows.isEmpty) {
    p.add('passages: at least one');
  } else {
    final seen = <String, int>{};
    for (final (i, r) in rows.indexed) {
      if (r is! Map) {
        p.add('passages[$i]: not an object');
      } else if (!ids.contains(r['source'])) {
        p.add('passages[$i]: source "${r['source']}" is not in sources');
      } else if (r['text'] is! String || (r['text'] as String).trim().isEmpty) {
        p.add('passages[$i]: text is empty');
      } else if (r['heading'] != null && r['heading'] is! String) {
        p.add('passages[$i]: heading must be text');
      } else if (seen[(r['text'] as String).trim()] case final j?) {
        p.add('passages[$i]: same text as passages[$j] (delete one)');
      } else {
        seen[(r['text'] as String).trim()] = i;
      }
    }
  }
  p.addAll(lostCharacters(draft));
  return p;
}
