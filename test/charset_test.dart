import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:lychnion_studio/lychnion_studio.dart';
import 'package:lychnion_studio/src/charset.dart';
import 'package:lychnion_studio/src/jis.dart';
import 'package:test/test.dart';

// The fixtures come from Python's own codecs (tool/make_jis_tables.py).

final _sjis = File('test/fixtures/shelters_sjis.html').readAsBytesSync();
final _euc = File('test/fixtures/shelters_euc.html').readAsBytesSync();

/// [page] with its charset name replaced by [to] (all ASCII).
Uint8List _named(Uint8List page, String to) => latin1.encode(
  latin1.decode(page).replaceFirst(RegExp('charset=[A-Za-z_-]+'), to),
);

Matcher _refused(String text) => throwsA(
  isA<CharsetProblem>().having((e) => e.message, 'message', contains(text)),
);

/// What [decode] makes of [bytes], `.` when it refuses them.
String _one(String Function(Uint8List) decode, List<int> bytes) {
  try {
    return decode(Uint8List.fromList(bytes));
  } on NotDecodable {
    return '.';
  }
}

void main() {
  group('decoders agree with Python', () {
    final trails = [
      for (var t = 0x40; t <= 0xfc; t++)
        if (t != 0x7f) t,
    ];

    test('Shift_JIS: every two-byte character of cp932', () {
      final lines = File('test/fixtures/cp932.txt').readAsLinesSync();
      expect(lines, hasLength(31 + 16 + 3));
      var characters = 0;
      for (final line in lines) {
        final lead = int.parse(line.substring(0, 2), radix: 16);
        final want = line.substring(3);
        expect(want.length, trails.length);
        final got = [
          for (final t in trails) _one(decodeShiftJis, [lead, t]),
        ].join();
        expect(got, want, reason: 'lead byte ${line.substring(0, 2)}');
        characters += want.replaceAll('.', '').length;
      }
      expect(characters, 7724);
    });

    test('EUC-JP: every two- and three-byte character', () {
      // Python follows the old JIS table for these; browsers and Windows
      // (cp932) use the full-width forms, as here.
      const windows = {
        '\u301c': '\uff5e', '\u2016': '\u2225', '\u2212': '\uff0d', //
        '\u00a2': '\uffe0', '\u00a3': '\uffe1', '\u00ac': '\uffe2',
        '~': '\uff5e',
      };
      final lines = File('test/fixtures/euc_jp.txt').readAsLinesSync();
      expect(lines, hasLength(2 * 94));
      var onlyHere = 0;
      for (final line in lines) {
        final [hex, want] = line.split(' ');
        final lead = [
          for (var i = 0; i < hex.length; i += 2)
            int.parse(hex.substring(i, i + 2), radix: 16),
        ];
        for (var t = 0xa1; t <= 0xfe; t++) {
          final python = want[t - 0xa1];
          final got = _one(decodeEucJp, [...lead, t]);
          if (python == '.' && got != '.') {
            onlyHere++; // Compared with cp932 in the next test.
            expect(lead, hasLength(1));
          } else {
            expect(got, windows[python] ?? python, reason: '$hex $t');
          }
        }
      }
      expect(onlyHere, 457);
    });

    test('EUC-JP and Shift_JIS have the same two-byte characters', () {
      for (var p = 0; p < 94 * 94; p++) {
        final lead = p ~/ 188, trail = p % 188;
        expect(
          _one(decodeEucJp, [0xa1 + p ~/ 94, 0xa1 + p % 94]),
          _one(decodeShiftJis, [
            lead + (lead < 0x1f ? 0x81 : 0xc1),
            trail + (trail < 0x3f ? 0x40 : 0x41),
          ]),
          reason: 'pointer $p',
        );
      }
    });

    test('single bytes', () {
      for (var b = 0; b < 256; b++) {
        final kana = b >= 0xa1 && b <= 0xdf
            ? String.fromCharCode(0xff61 - 0xa1 + b)
            : '.';
        final ascii = b < 0x80 ? String.fromCharCode(b) : null;
        expect(_one(decodeShiftJis, [b]), ascii ?? kana, reason: '$b');
        expect(_one(decodeEucJp, [b]), ascii ?? '.', reason: '$b');
        expect(_one(decodeEucJp, [0x8e, b]), kana, reason: '8e $b');
      }
    });

    test('a character that is cut off or has a wrong second byte', () {
      for (final (decode, bytes, at) in [
        (decodeShiftJis, [0x61, 0x82], 1),
        (decodeShiftJis, [0x82, 0xa0, 0x82, 0x22], 2),
        (decodeEucJp, [0xa4, 0xa2, 0xa4], 2),
        (decodeEucJp, [0xa4, 0x3c], 0),
        (decodeEucJp, [0x8f, 0xb0], 0),
        (decodeEucJp, [0x8f, 0xb0, 0x3c], 0),
      ]) {
        expect(
          () => decode(Uint8List.fromList(bytes)),
          throwsA(isA<NotDecodable>().having((e) => e.offset, 'offset', at)),
        );
      }
    });
  });

  group('pages', () {
    test('in both encodings become the same guide text', () {
      for (final page in [_sjis, _euc]) {
        final t = pageText(decodePage(page, isHtml: true));
        expect(t.title, '避難所一覧｜サンプル市');
        final ps = passages(cleanLines(t.text));
        expect(ps.map((p) => p.heading), ['① 髙台地区', '② 海側の地区']);
        expect(
          ps.first.text,
          '髙台小学校、宮﨑公園、㈱サンプル体育館が指定避難所です。'
          '開設は午前９時～午後５時です。',
        );
        expect(ps.last.text, contains('表示板のある高い建物'));
        expect(ps.last.text, contains('ﾊｻﾞｰﾄﾞﾏｯﾌﾟ'));
      }
    });

    test('saved files too; a text file must be UTF-8', () async {
      final tmp = Directory.systemTemp.createTempSync('charset');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final p = await readPage('test/fixtures/shelters_sjis.html');
      expect(p.text, contains('髙台小学校'));
      final txt = File('${tmp.path}/a.txt')..writeAsBytesSync(_sjis);
      await expectLater(
        readPage(txt.path),
        throwsA(
          isA<PageError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('looks like Shift_JIS'),
              contains('save it again as UTF-8'),
              isNot(contains('page')),
            ),
          ),
        ),
      );
    });

    test('a saved page whose <meta> does not fit its bytes', () async {
      final tmp = Directory.systemTemp.createTempSync('charset');
      addTearDown(() => tmp.deleteSync(recursive: true));
      for (final (page, name) in [
        // Saved again as UTF-8, with the old <meta>.
        (utf8.encode('<meta charset="shift_jis"><p>避難所</p>'), 'UTF-8'),
        (_named(_euc, 'charset=shift_jis'), 'EUC-JP'),
        (_named(_sjis, 'charset=utf-8'), 'Shift_JIS'),
      ]) {
        final f = File('${tmp.path}/a.html')..writeAsBytesSync(page);
        await expectLater(
          readPage(f.path),
          throwsA(
            isA<PageError>().having(
              (e) => e.message,
              'message',
              allOf(contains('looks like $name'), contains('Copy its text')),
            ),
          ),
        );
      }
    });

    test('a <meta> far into the page counts', () {
      final late = [...ascii.encode('<!-- ${'x' * 5000} -->'), ..._sjis];
      expect(
        decodePage(Uint8List.fromList(late), isHtml: true),
        contains('髙台'),
      );
    });

    test('the names of the character sets', () {
      for (final name in [
        'shift_jis', 'Shift-JIS', 'x-sjis', 'SJIS', 'windows-31j', //
        'MS_Kanji', 'ms932', 'csShiftJIS', 'cp932',
      ]) {
        final t = decodePage(_sjis, header: name, isHtml: true);
        expect(t, contains('髙台'), reason: name);
      }
      for (final name in ['euc-jp', 'EUC-JP', 'x-euc-jp', 'eucJP']) {
        final t = decodePage(_euc, header: name, isHtml: true);
        expect(t, contains('髙台'), reason: name);
      }
    });

    test('a byte order mark, then the server, then the page', () {
      final bom = utf8.encode('\ufeff<meta charset="shift_jis">避難所');
      expect(
        decodePage(bom, header: 'euc-jp', isHtml: true),
        '<meta charset="shift_jis">避難所',
      );
      // A server that converts pages leaves the old <meta> in them.
      final converted = utf8.encode('<meta charset="shift_jis">避難所');
      expect(
        decodePage(converted, header: 'UTF-8', isHtml: true),
        endsWith('避難所'),
      );
      expect(
        decodePage(
          _named(_sjis, 'charset=euc-jp'),
          header: 'sjis',
          isHtml: true,
        ),
        contains('髙台'),
      );
    });

    test('without a name: UTF-8, or refused', () {
      expect(decodePage(utf8.encode('避難所'), isHtml: true), '避難所');
      for (final (page, name) in [(_sjis, 'Shift_JIS'), (_euc, 'EUC-JP')]) {
        expect(
          () => decodePage(_named(page, ''), isHtml: true),
          _refused('looks like $name'),
        );
      }
      expect(
        () => decodePage(Uint8List.fromList([0xff, 0x80]), isHtml: true),
        _refused('does not name its character set'),
      );
    });

    test('with a wrong name: refused, never garbled', () {
      final u8 = utf8.encode('<p>避難所はこちらです</p>');
      final short = Uint8List.fromList([0xa4, 0xa2, 0xa4, 0xa4]); // あい
      for (final (page, name) in [
        (_sjis, 'utf-8'),
        (_sjis, 'euc-jp'),
        (_euc, 'utf-8'),
        (_euc, 'shift_jis'),
        (short, 'shift_jis'), // valid Shift_JIS: ､｢､､
        (u8, 'shift_jis'),
        (u8, 'euc-jp'),
        (utf8.encode('あい'), 'shift_jis'), // valid Shift_JIS: 縺ゅ＞
      ]) {
        expect(
          () => decodePage(page, header: name, isHtml: true),
          throwsA(
            isA<CharsetProblem>().having(
              (e) => e.message,
              'message',
              allOf(contains('should be in'), contains('looks like')),
            ),
          ),
          reason: name,
        );
      }
    });

    test('damaged bytes and gaiji are refused with their line', () {
      final bad = [...ascii.encode('<p>\n'), 0x82, 0xa0, 0xff];
      expect(
        () => decodePage(
          Uint8List.fromList(bad),
          header: 'shift_jis',
          isHtml: true,
        ),
        _refused('line 2'),
      );
      expect(
        () => decodePage(
          Uint8List.fromList([0x82, 0xa0, 0xf0, 0x40]),
          header: 'shift_jis',
          isHtml: true,
        ),
        _refused('gaiji'),
      );
    });

    test('other character sets are refused, also without a name', () {
      final jis = ascii.encode('<p>\x1b\$B\x24\x22\x1b(B</p>'); // あ
      expect(() => decodePage(jis, isHtml: true), _refused('ISO-2022-JP'));
      for (final page in [
        [0xff, 0xfe, 0x42, 0x30],
        [0xfe, 0xff, 0x30, 0x42],
        [0x3c, 0x00, 0x70, 0x00], // no byte order mark
      ]) {
        expect(
          () => decodePage(Uint8List.fromList(page), isHtml: true),
          _refused('UTF-16'),
        );
      }
      expect(
        () => decodePage(ascii.encode('x'), header: 'big\x1b5', isHtml: true),
        _refused('"big?5"'),
      );
    });

    test('where a page names its character set', () {
      for (final (html, want) in [
        ('<meta charset="Shift_JIS">', 'Shift_JIS'),
        ("<META CHARSET = 'x-sjis' />", 'x-sjis'),
        ('<meta charset=euc-jp>', 'euc-jp'),
        (
          '<meta content="text/html; charset=euc-jp" http-equiv=content-type>',
          'euc-jp',
        ),
        ('<?xml version="1.0" encoding="Shift_JIS"?><html>', 'Shift_JIS'),
        ('<?xml version="1.0" encoding="a"?><meta charset="b">', 'b'),
        ('<!-- <meta charset="a"> --><meta charset="b">', 'b'),
        ('<!-- <meta charset="a">', null),
        ('<p title="<meta charset=a>"><meta charset="b">', 'b'),
        ('<meta name="description" content="charset=a">', null),
        ('<meta name="x" data-charset="a">', null),
        ('<meta charset=""><meta charset="b">', 'b'),
        ('<meta charset="utf-16">', 'utf-8'),
        ('<metadata charset="a">', null),
        ('<meta charset="a', null),
        ('<p>charset=a</p>', null),
        ('${' ' * 5000}<meta charset="a">', 'a'),
        ('${' ' * 65536}<meta charset="a">', null),
        ('<script>w("<meta charset=a>")</script><meta charset="b">', 'b'),
        ('<title><meta charset="a"></title>', null),
        ('<script><meta charset="a">', null),
      ]) {
        expect(declaredCharset(ascii.encode(html)), want, reason: html);
      }
    });
  });
}
