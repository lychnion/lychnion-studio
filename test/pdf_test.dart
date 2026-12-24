import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:lychnion_studio/lychnion_studio.dart';
import 'package:lychnion_studio/src/pdf_font.dart' show tidy;
import 'package:test/test.dart';

import 'pdf_maker.dart';

Matcher refused(String text) => throwsA(
  isA<PdfProblem>().having((e) => e.message, 'message', contains(text)),
);

Future<List<String>> linesOf(Uint8List pdf) async => [
  for (final p in (await readPdf(pdf)).pages) ...p.lines,
];

/// A shelter list with ruled lines: a district over two rows, a name that
/// wraps, an empty cell.
String get _table => [
  for (final y in [700, 670, 610]) rule(50, y, 500, y),
  // The district is one cell for both rows.
  rule(120, 640, 500, 640),
  for (final x in [50, 120, 250, 400, 500]) rule(x, 610, x, 700),
  at(55, 680, '地区'),
  at(125, 680, '避難所'),
  at(255, 680, '電話'),
  at(405, 680, '収容人数'),
  at(55, 635, '中央'),
  at(125, 658, 'みなと小学校'),
  at(125, 646, '体育館'),
  at(255, 650, '000-111'),
  at(405, 650, '350'),
  at(125, 620, '東公民館'),
  at(405, 620, '80'),
].join();

void main() {
  group('the text of a PDF', () {
    test('Japanese, with a wrapped paragraph and the page number', () async {
      final text = await readPdf(
        pdfPages([
          at(50, 750, '地震に備える', size: 16) +
              at(50, 700, '地震のときは、まず自分の身を守ってください。揺れが収まったら、火の') +
              at(50, 685, '元を確かめ、出口を開けてください。') +
              at(290, 20, '- 1 -'),
          at(50, 700, '次のページ'),
        ]),
      );
      expect(text.title, '地震に備える');
      expect(text.notes, isEmpty);
      expect(text.pages.map((p) => p.number), [1, 2]);
      expect(text.pages.first.lines, [
        '地震に備える',
        '地震のときは、まず自分の身を守ってください。揺れが収まったら、火の元を確かめ、出口を開けてください。',
      ]);
    });

    test('a title the PDF names; names of files are not titles', () async {
      Future<String> title(String info) async => (await readPdf(
        pdfPages([at(50, 700, '本文')], trailer: '/Info << /Title $info >>'),
      )).title;
      expect(await title('<feff9632707d>'), '防災');
      // Shift_JIS, as older programs write it.
      expect(await title('<96688dd0>'), '防災');
      expect(await title('(Microsoft Word - a.doc)'), '本文');
      expect(await title('(hinanjo.xlsx)'), '本文');
      expect(await title('(<8169>)'), '本文');
    });

    test('older fonts in Shift_JIS and EUC-JP; gaiji are marked', () async {
      String font(String cmap) => mincho.replaceFirst('UniJIS-UTF16-H', cmap);
      const show = 'BT /F1 10 Tf 50 700 Td ';
      expect(
        await linesOf(
          pdfPages([
            '$show<94f093ef8f8a41b1> Tj ET',
          ], font: font('90ms-RKSJ-H')),
        ),
        ['避難所Aｱ'],
      );
      // F040 is a character of one organisation.
      expect(
        await linesOf(
          pdfPages([
            '$show<f04094f093ef8f8a94f093ef8f8a> Tj ET',
          ], font: font('90ms-RKSJ-H')),
        ),
        ['\ufffd避難所避難所'],
      );
      expect(
        await linesOf(
          pdfPages(['$show<c8f2c6f1bdea> Tj ET'], font: font('EUC-H')),
        ),
        ['避難所'],
      );
      expect(
        await linesOf(pdfPages(['$show<487246713d6a> Tj ET'], font: font('H'))),
        ['避難所'],
      );
    });

    test('radicals become the characters people type', () {
      expect(tidy('⾼⻑神⼾⻘'), '高長神戸青');
      expect(tidy('\uf0b7', symbols: true), '・');
      expect(tidy('\uf0b7'), '\uf0b7');
      expect(tidy('a\u0003'), 'a\ufffd');
    });

    test('hidden text is left out: invisible, layers off, outside', () async {
      final pdf = pdfPages(
        [
          'BT /F1 10 Tf 3 Tr 50 720 Td ${utf16Hex('見えない')} Tj 0 Tr ET\n'
              '/OC /L1 BDC ${at(50, 700, '隠れた層')} EMC\n'
              '/OC /L2 BDC ${at(50, 680, '見える層')} EMC\n'
              '${at(50, 900, 'ページの外')}',
        ],
        resources: '/Properties << /L1 5 0 R /L2 6 0 R >>',
        catalog:
            '/OCProperties << /OCGs [5 0 R 6 0 R] /D << /OFF [5 0 R] >> >>',
        more: [
          latin1.encode('<< /Type /OCG /Name (a) >>'),
          latin1.encode('<< /Type /OCG /Name (b) >>'),
        ],
      );
      expect(await linesOf(pdf), ['見える層']);
    });

    test('furigana and characters drawn twice for bold', () async {
      expect(
        await linesOf(
          pdfPages([
            at(50, 700, '避難所', size: 12) +
                at(50.3, 700, '避難所', size: 12) +
                at(52, 712, 'ひなん', size: 5),
          ]),
        ),
        ['避難所'],
      );
    });

    test('columns stay apart, a line in two goes is one line', () async {
      final text = await readPdf(
        pdfPages([
          at(50, 700, '左の段の一行目') +
              at(50, 685, '左の段の二行目') +
              at(300, 700, '右の段の一行目') +
              at(300, 685, '右の段の二行目') +
              at(50, 600, 'まず') +
              at(90, 600, '守る') +
              at(70, 600, '身を', font: 'F2'),
        ]),
      );
      expect(text.pages.single.lines, [
        '左の段の一行目',
        '左の段の二行目',
        '右の段の一行目',
        '右の段の二行目',
        'まず身を守る',
      ]);
    });

    test('a page on its side, and vertical writing', () async {
      expect(
        await linesOf(
          pdfPages([
            'BT /F1 10 Tf 0 1 -1 0 300 100 Tm ${utf16Hex('横長の表')} Tj ET',
          ]),
        ),
        ['横長の表'],
      );
      expect(
        await linesOf(
          pdfPages([
            '${at(300, 700, '避難')}${at(280, 700, '場所')}',
          ], font: mincho.replaceFirst('UTF16-H', 'UTF16-V')),
        ),
        ['避難', '場所'],
      );
    });
  });

  group('tables', () {
    test('ruled lines: one row per line, whatever wraps or is empty', () async {
      final text = await readPdf(pdfPages([_table]));
      expect(text.pages.single.lines, [
        '地区 | 避難所 | 電話 | 収容人数',
        '中央 | みなと小学校体育館 | 000-111 | 350',
        '中央 | 東公民館 |  | 80',
      ]);
      expect(text.notes, isEmpty);
    });

    test('ruled lines drawn as thin filled boxes', () async {
      final boxes = [
        for (final y in [700, 670, 640]) '50 $y 200 0.5 re f\n',
        for (final x in [50, 150, 250]) '$x 640 0.5 60 re f\n',
      ].join();
      expect(
        await linesOf(
          pdfPages([
            boxes +
                at(55, 680, '名称') +
                at(155, 680, '住所') +
                at(55, 650, '東公民館') +
                at(155, 650, '東町1-2'),
          ]),
        ),
        ['名称 | 住所', '東公民館 | 東町1-2'],
      );
    });

    test('no ruled lines: gaps are marked, and the publisher told', () async {
      final text = await readPdf(
        pdfPages([
          [
            for (final (i, r) in [
              ('東公民館', '東町1-2'),
              ('西公民館', '西町3'),
              ('南公民館', '南町4'),
            ].indexed)
              at(50, 700 - i * 20, r.$1) + at(200, 700 - i * 20, r.$2),
          ].join(),
        ]),
      );
      expect(text.pages.single.lines.first, '東公民館 | 東町1-2');
      expect(text.notes.single, contains('page 1: columns or a table'));
    });

    test('a frame around text and lines through words are no table', () async {
      expect(
        await linesOf(
          pdfPages([
            '40 640 300 100 re S\n'
                '${rule(75, 640, 75, 740)}'
                '${at(50, 700, '避難所の一覧です')}${at(50, 680, '確かめてください')}',
          ]),
        ),
        ['避難所の一覧です', '確かめてください'],
      );
    });

    test('a character drawn as a picture is reported', () async {
      final text = await readPdf(
        pdfPages([
          '${at(50, 700, '様式')}${at(80, 700, '市担当者')}'
              '70 699 m 70 709 79 709 79 704 c 79 699 72 699 70 699 c f\n',
        ]),
      );
      expect(text.notes.single, contains('rare kanji'));
    });
  });

  group('refused instead of garbage:', () {
    // A font in the file that does not say what its shapes are.
    final embedded = pdfStream(latin1.encode('no font'));
    test('codes without characters', () async {
      const font =
          '<< /Type /Font /Subtype /Type0 /BaseFont /A+B /Encoding '
          '/Identity-H /DescendantFonts [<< /Subtype /CIDFontType2 '
          '/FontDescriptor << /FontFile2 5 0 R /Flags 4 >> >>] >>';
      final pdf = pdfPages(
        ['BT /F1 10 Tf 50 700 Td <0101010201030104010501060107> Tj ET'],
        font: font,
        more: [embedded],
      );
      await expectLater(readPdf(pdf), refused('garbage'));
    });

    test('letters that are only numbers of shapes', () async {
      for (final encoding in [
        '',
        '/Encoding << /Differences [65 /g1 /g2 /g3 /g4 /g5 /g6] >>',
      ]) {
        final pdf = pdfPages(
          ['BT /F1 10 Tf 50 700 Td (ABCDEF) Tj ET'],
          font:
              '<< /Type /Font /Subtype /TrueType /BaseFont /A+B $encoding '
              '/FontDescriptor << /FontFile2 5 0 R /Flags 4 >> >>',
          more: [embedded],
        );
        await expectLater(readPdf(pdf), refused('garbage'));
      }
    });

    test('Japanese bytes taken for Latin letters', () async {
      final pdf = pdfPages(
        ['BT /F1 10 Tf 50 700 Td <94f093ef8f8a82cc88ea979782c582b7> Tj ET'],
        font:
            '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
            '/Encoding /WinAnsiEncoding >>',
      );
      await expectLater(readPdf(pdf), refused('garbage'));
    });

    test('a page of random kanji, in a Japanese guide', () async {
      final f = File('${Directory.systemTemp.createTempSync().path}/a.pdf')
        ..writeAsBytesSync(
          pdfPages([
            at(
              50,
              700,
              String.fromCharCodes([
                for (var i = 0; i < 30; i++) 0x4e00 + i * 577,
              ]),
            ),
          ]),
        );
      addTearDown(() => f.parent.deleteSync(recursive: true));
      await expectLater(
        makeDraft(id: 'x', publisher: 'p', sources: [f.path]),
        throwsA(isA<PageError>()),
      );
      final zh = await makeDraft(
        id: 'x',
        publisher: 'p',
        sources: [f.path],
        language: 'zh',
      );
      expect(zh['passages'], hasLength(1));
    });

    test('a scan, also with the text a scanner guessed', () async {
      final image = pdfStream(
        [0],
        '/Type /XObject /Subtype /Image /Width 1 /Height 1 '
        '/BitsPerComponent 8 /ColorSpace /DeviceGray',
      );
      const scan = 'q 600 0 0 800 0 0 cm /I Do Q\n';
      Uint8List pages(List<String> c) =>
          pdfPages(c, resources: '/XObject << /I 5 0 R >>', more: [image]);
      await expectLater(readPdf(pages([scan])), refused('only pictures'));
      await expectLater(
        readPdf(pages(['$scan BT 3 Tr /F1 10 Tf ${utf16Hex('推測')} Tj ET'])),
        refused('only pictures'),
      );
      // One scanned page among others is left out, and said so.
      final text = await readPdf(pages([at(50, 700, '本文'), scan]));
      expect(text.pages, hasLength(1));
      expect(text.notes.single, startsWith('page 2: left out'));
    });

    test('damaged files, and ones that are no PDF', () async {
      final good = pdfPages([at(50, 700, '本文')]);
      for (final bytes in [
        Uint8List(0),
        latin1.encode('%PDF-1.7\nhello'),
        Uint8List.sublistView(good, 0, 200),
      ]) {
        await expectLater(readPdf(bytes), throwsA(isA<PdfProblem>()));
      }
      // Without its table of contents a PDF can still be read.
      expect(
        await linesOf(latin1.encode(latin1.decode(good).split('xref').first)),
        ['本文'],
      );
      // A part that cannot be unpacked is not left out silently.
      final cut = pdfFile([
        latin1.encode('<< /Type /Catalog /Pages 2 0 R >>'),
        latin1.encode('<< /Type /Pages /Count 1 /Kids [3 0 R] >>'),
        latin1.encode('<< /Type /Page /Parent 2 0 R /Contents 4 0 R >>'),
        pdfStream([0x78, 0x9c, 1, 2, 3, 4], '/Filter /FlateDecode'),
      ]);
      await expectLater(readPdf(cut), refused('damaged'));
      // One that ends too early: its text stays, with a warning.
      final random = Random(1);
      final whole = zlib.encode(
        latin1.encode(
          at(50, 700, '本文') +
              [
                for (var i = 0; i < 3000; i++) '${random.nextInt(1 << 30)} g\n',
              ].join(),
        ),
      );
      final early = await readPdf(
        pdfFile([
          latin1.encode('<< /Type /Catalog /Pages 2 0 R >>'),
          latin1.encode('<< /Type /Pages /Count 1 /Kids [3 0 R] >>'),
          latin1.encode(
            '<< /Type /Page /Parent 2 0 R /Contents 4 0 R '
            '/Resources << /Font << /F1 $mincho >> >> >>',
          ),
          pdfStream(
            whole.sublist(0, whole.length ~/ 2),
            '/Filter /FlateDecode',
          ),
        ]),
      );
      expect(early.pages.single.lines, ['本文']);
      expect(early.notes.single, contains('text may be missing'));
    });

    test('a password', () async {
      final zero = '<${'00' * 32}>';
      final pdf = pdfPages(
        [at(50, 700, '本文')],
        trailer:
            '/ID [<00> <00>] /Encrypt << /Filter /Standard /V 1 /R 2 /P -4 '
            '/O $zero /U $zero >>',
      );
      await expectLater(readPdf(pdf), refused('password'));
    });
  });

  group('limits:', () {
    test('pages', () async {
      final pdf = pdfPages([for (var i = 0; i < 4; i++) at(50, 700, '本文')]);
      await expectLater(
        readPdf(pdf, limits: const PdfLimits(pages: 3)),
        refused('more than 3 pages'),
      );
    });

    Uint8List packed(List<int> data, String filter) => pdfFile([
      latin1.encode('<< /Type /Catalog /Pages 2 0 R >>'),
      latin1.encode('<< /Type /Pages /Count 1 /Kids [3 0 R] >>'),
      latin1.encode('<< /Type /Page /Parent 2 0 R /Contents 4 0 R >>'),
      pdfStream(data, '/Filter $filter'),
    ]);

    test('a small file that unpacks to a large one', () async {
      final data = zeros(80 << 20);
      expect(data.length, lessThan(1 << 20));
      await expectLater(
        readPdf(packed(data, '/FlateDecode')),
        refused('unpacks to far more'),
      );
    });

    test('packed twice: the memory limit', () async {
      await expectLater(
        readPdf(
          packed(zeros(600 << 20, times: 2), '[/FlateDecode /FlateDecode]'),
          limits: const PdfLimits(memoryBytes: 200 << 20),
        ),
        refused('too much memory'),
      );
    });

    test('a font that names billions of characters', () async {
      final pdf = pdfPages(
        ['BT /F1 10 Tf <0001> Tj ET'],
        font: mincho
            .replaceFirst('UniJIS-UTF16-H', 'Identity-H')
            .replaceFirst('/Subtype', '/ToUnicode 5 0 R /Subtype'),
        more: [
          pdfStream(
            latin1.encode(
              '1 beginbfrange <00000000> <7fffffff> <0041> endbfrange',
            ),
          ),
        ],
      );
      final text = await readPdf(
        pdf,
        limits: const PdfLimits(
          memoryBytes: 400 << 20,
          time: Duration(seconds: 20),
        ),
      );
      expect(text.pages.single.lines, ['B']);
    });

    test('time', () async {
      await expectLater(
        readPdf(
          pdfPages([at(50, 700, '本文')]),
          limits: const PdfLimits(time: Duration.zero),
        ),
        refused('not read within'),
      );
    });

    test('a drawing that contains itself', () async {
      final pdf = pdfPages(
        ['/X Do'],
        resources: '/XObject << /X 5 0 R >>',
        more: [pdfStream(latin1.encode('/X Do /X Do'), '/Subtype /Form')],
      );
      await expectLater(readPdf(pdf), refused('holds too much'));
    });
  });

  group('draft', () {
    late HttpServer server;
    late String base;
    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      base = 'http://127.0.0.1:${server.port}';
      server.listen((req) async {
        final r = req.response;
        switch (req.uri.path) {
          case '/a.pdf':
            r.headers.set('content-type', 'application/pdf');
            r.add(pdfPages([at(50, 750, '# 避難所一覧'), _table]));
          case '/unnamed.pdf':
            r.headers.set('content-type', 'application/octet-stream');
            r.add(pdfPages([at(50, 750, '避難所一覧')]));
          case '/zip':
            r.headers.set('content-type', 'application/octet-stream');
            r.write('PK');
          case '/large.pdf':
            r.headers.set('content-type', 'application/pdf');
            r.add(Uint8List(maxPageBytes + 1));
        }
        await r.close().catchError((Object _) {});
      });
    });
    tearDown(() => server.close(force: true));

    test('from an address: passages by page, short ones too', () async {
      final notes = <String>[];
      final d = await makeDraft(
        id: 'jp.city.sample',
        publisher: 'サンプル市',
        sources: ['$base/a.pdf'],
        onNote: notes.add,
      );
      final source = (d['sources'] as List).single as Map;
      expect(source['url'], '$base/a.pdf');
      expect(source['title'], '# 避難所一覧');
      expect(
        [
          for (final p in d['passages'] as List)
            ((p as Map)['heading'], p['text']),
        ],
        [
          ('1ページ', '避難所一覧'),
          (
            '2ページ',
            '地区 | 避難所 | 電話 | 収容人数\n'
                '中央 | みなと小学校体育館 | 000-111 | 350\n'
                '中央 | 東公民館 | | 80',
          ),
        ],
      );
      expect(notes, isEmpty);
      expect(draftProblems(d), isEmpty);
    });

    test('PDFs without a name for their type; other files', () async {
      expect((await readPage('$base/unnamed.pdf')).pdf!.title, '避難所一覧');
      Matcher error(String text) => throwsA(
        isA<PageError>().having((e) => e.message, 'm', contains(text)),
      );
      await expectLater(readPage('$base/zip'), error('not a web page or PDF'));
      await expectLater(readPage('$base/large.pdf'), error('larger than 5 MB'));
    });
  });
}
