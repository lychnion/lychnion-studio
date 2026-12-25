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

/// A sentence in lines of the same length, as on a printed page.
const paragraph = [
  '大雨のときは川の近くに行かないようにして、早めに高いところへ逃げて',
  'ください、また家の人にも行き先を必ず伝えてからゆっくりと出かけるよ',
  'うにしましょうと書かれた紙を玄関のよく見えるところに貼っておくと安',
  '心です。',
];

void main() {
  group('the text of a PDF', () {
    test('Japanese, with a wrapped paragraph and the page number', () async {
      final text = await readPdf(
        pdfPages([
          at(50, 750, '地震に備える', size: 16) +
              [
                for (final (i, l) in paragraph.indexed) at(50, 700 - 15 * i, l),
              ].join() +
              at(290, 20, '- 1 -'),
          at(50, 700, '次のページ'),
        ]),
      );
      expect(text.title, '地震に備える');
      expect(text.notes, isEmpty);
      expect(text.pages.map((p) => p.number), [1, 2]);
      expect(text.pages.first.lines, ['地震に備える', paragraph.join()]);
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
        '中央 | みなと小学校 / 体育館 | 000-111 | 350',
        '中央 | 東公民館 |  | 80',
      ]);
      expect(text.notes.single, contains('several rows'));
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

    // Here, not with the other pages: test files run at the same time in one
    // program, and the limit counts all of its memory.
    test('a page made to fill the memory is stopped', () async {
      // Each paragraph opens all the unclosed <b> again: gigabytes.
      final page =
          '<p>${[for (var i = 0; i < 1000; i++) '<b a$i>'].join()}'
          '${'<p>x' * 100000}';
      await expectLater(
        makeDraft(
          id: 'x',
          publisher: 'p',
          sources: ['page1'],
          read: (s) async => (text: page, isHtml: true, url: s, pdf: null),
          pageLimits: const PageLimits(memoryBytes: 200 << 20),
        ),
        throwsA(
          isA<PageError>().having(
            (e) => e.message,
            'message',
            contains('needs too much memory'),
          ),
        ),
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

    test('time: a busy reader is stopped', () async {
      // About a million commands on each page.
      final busy = '0 g ' * 1000000;
      final pdf = pdfPages([for (var i = 0; i < 20; i++) busy]);
      final clock = Stopwatch()..start();
      await expectLater(
        readPdf(pdf, limits: const PdfLimits(time: Duration(seconds: 1))),
        refused('not read within 1 s'),
      );
      expect(clock.elapsed, lessThan(const Duration(seconds: 20)));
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

  group('from the review:', () {
    String show(String setup, String text) =>
        'BT /F1 10 Tf $setup ${utf16Hex(text)} Tj ET\n';

    test('narrow digits are not copies of each other', () async {
      for (final setup in [
        '35 Tz 50 700 Td',
        '39 Tz -0.2 Tc 50 700 Td',
        '3.5 0 0 10 50 700 Tm',
      ]) {
        expect(await linesOf(pdfPages([show(setup, '000-1122 定員1100人')])), [
          '000-1122 定員1100人',
        ]);
      }
    });

    test('a page number goes, an emergency number stays', () async {
      final text = await readPdf(
        pdfPages([
          for (var i = 0; i < 3; i++)
            at(50, 700, '本文') + at(290, 20, '${i + 4}'),
          at(50, 700, '救急の番号') + at(50, 40, '119'),
          at(50, 760, '110') + at(50, 700, '警察'),
          // They count along, but on two pages only.
          for (final n in ['118', '119']) at(50, 700, '番号') + at(50, 40, n),
          // Three that count along, but not in the margin.
          for (var i = 0; i < 3; i++)
            at(50, 780, '1月') + at(50, 700, '定員') + at(50, 400, '${120 + i}'),
        ]),
      );
      expect(text.pages.map((p) => p.lines), [
        ['本文'],
        ['本文'],
        ['本文'],
        ['救急の番号', '119'],
        ['110', '警察'],
        ['番号', '118'],
        ['番号', '119'],
        for (var i = 0; i < 3; i++) ['1月', '定員', '${120 + i}'],
      ]);
    });

    test('missing parts are named', () async {
      Uint8List pages(String contents, {String kids = '3 0 R 5 0 R'}) =>
          pdfFile([
            latin1.encode('<< /Type /Catalog /Pages 2 0 R >>'),
            latin1.encode(
              '<< /Type /Pages /Count 2 /Kids [$kids] /Resources '
              '<< /Font << /F1 $mincho >> >> >>',
            ),
            latin1.encode('<< /Type /Page /Parent 2 0 R /Contents 4 0 R >>'),
            pdfStream(latin1.encode(at(50, 700, '本文'))),
            latin1.encode(
              '<< /Type /Page /Parent 2 0 R /Contents $contents >>',
            ),
          ]);
      for (final c in ['99 0 R', '(x)', '[99 0 R]']) {
        final text = await readPdf(pages(c));
        expect(text.notes, ['page 2: left out, damaged.'], reason: c);
      }
      expect(
        (await readPdf(pages('[4 0 R 99 0 R]'))).notes.single,
        startsWith('page 2: damaged, text may be missing'),
      );
      // A page that is missing from the list keeps its number.
      final text = await readPdf(pages('4 0 R', kids: '99 0 R 3 0 R'));
      expect(text.pages.single.number, 2);
      expect(text.notes, ['page 1: left out, damaged.']);
      // A group whose pages are missing.
      expect(
        (await readPdf(
          pages('4 0 R', kids: '<< /Type /Pages /Kids 99 0 R >> 3 0 R'),
        )).notes,
        ['page 1: left out, damaged.'],
      );
      // A drawing that is not there.
      expect(
        (await readPdf(pdfPages(['${at(50, 700, '本文')}/X Do']))).notes.single,
        contains('text may be missing'),
      );
    });

    final image = pdfStream(
      [0],
      '/Type /XObject /Subtype /Image /Width 1 /Height 1 '
      '/BitsPerComponent 8 /ColorSpace /DeviceGray',
    );
    Uint8List withImage(String content) => pdfPages(
      [content],
      resources:
          '/XObject << /I 5 0 R >> '
          '/ExtGState << /G << /ca 0.3 >> /M << /BM /Multiply >> '
          '/N << /BM /Normal >> /A << /ca 1 >> >>',
      more: [image],
    );

    test('a large picture beside text is named', () async {
      final text = await readPdf(
        withImage('${at(50, 750, '避難所一覧')}q 500 0 0 600 50 100 cm /I Do Q'),
      );
      expect(text.pages.single.lines, ['避難所一覧']);
      expect(text.notes.single, contains('large pictures'));
    });

    test('text a scanner guessed, drawn under the scan', () async {
      await expectLater(
        readPdf(withImage('${at(50, 700, '避難所')}q 600 0 0 800 0 0 cm /I Do Q')),
        refused('only pictures'),
      );
    });

    test('text that is painted over or cut off is left out', () async {
      final text = await readPdf(
        withImage(
          '${at(50, 700, '定員500人')}1 g 45 695 100 20 re f 0 g\n'
          '${at(50, 700, '定員200人')}'
          'q 0 0 300 650 re W n ${at(50, 600, '見える')}'
          '${at(320, 600, '切れた')}Q\n',
        ),
      );
      expect(text.pages.single.lines, ['定員200人', '見える']);
      expect(text.notes.single, contains('was left out'));
    });

    test('a marker, a frame, a strike and a background hide nothing', () async {
      final text = await readPdf(
        withImage(
          '1 1 0 rg 45 695 100 20 re f 0 g ${at(50, 700, '背景')}'
          '${at(50, 660, '透ける')}q /G gs 45 655 100 20 re f Q\n'
          '${at(50, 620, '重ねる')}q /M gs 45 615 100 20 re f Q\n'
          '${at(50, 580, '枠の中')}40 570 200 30 re 41 571 198 28 re f*\n'
          '${at(50, 540, '取り消し')}50 543 40 1 re f\n'
          // One setting does not undo another.
          '${at(50, 500, '透明のまま')}q /G gs /N gs 45 495 100 20 re f Q\n'
          '${at(50, 460, '混ぜたまま')}q /M gs /A gs 45 455 100 20 re f Q\n'
          // Lines apart are no box, and text can cut a shape out.
          '20 400 m 300 400 l 20 750 m 300 750 l 20 760 m 300 760 l f\n'
          'q BT /F1 10 Tf 4 Tr 50 300 Td ${utf16Hex('東')} Tj ET '
          '0 0 600 800 re f Q\n',
        ),
      );
      expect(text.pages.single.lines, [
        '背景',
        '透ける',
        '重ねる',
        '枠の中',
        '取り消し',
        '透明のまま',
        '混ぜたまま',
        '東',
      ]);
      expect(text.notes, isEmpty);
    });

    test('letters that only cut out a shape', () async {
      const cut = 'q BT /F1 10 Tf 7 Tr 50 300 Td ';
      final letters = '$cut${utf16Hex('使用不可')} Tj ET ';
      final body = at(50, 700, '本文');
      // Painted into: a box, a picture, a shading, other letters.
      for (final (paint, more) in [
        ('45 295 100 20 re f', ''),
        ('45 295 m 145 295 l 145 315 l 45 315 l f', ''),
        ('q 100 0 0 20 45 295 cm /I Do Q', ''),
        ('/S sh', ''),
        // Strips that meet in the middle of the letters, and a thick line.
        ('45 290 100 13.5 re f 45 303.5 100 13.5 re f', ''),
        ('20 w 45 297 m 145 297 l S', ''),
        ('0 Tr BT /F1 40 Tf 48 280 Td ${utf16Hex('■')} Tj ET', '■'),
      ]) {
        final text = await readPdf(withImage('$body$letters$paint Q\n'));
        // The large square reaches over all four.
        expect(text.pages.single.lines, [
          '本文',
          '使用不可',
          if (more.isNotEmpty) more,
        ], reason: paint);
        expect(text.notes, isEmpty, reason: paint);
      }
      // Nothing painted there: no paint, elsewhere, before, or after the end.
      for (final page in [
        '$body$letters Q',
        '$body${letters}45 500 100 20 re f Q',
        '$body${letters}45 295 100 20 re n Q',
        '45 295 100 20 re f $body$letters Q',
        '$body$letters Q 45 295 100 20 re f',
      ]) {
        final text = await readPdf(pdfPages([page]));
        expect(text.pages.single.lines, ['本文'], reason: page);
        expect(text.notes, [contains('not painted was left out')]);
      }
      // Two of them: only what both cut out can be seen.
      final two = await readPdf(
        pdfPages([
          '$body$letters BT 50 400 Td ${utf16Hex('乙')} Tj ET '
              '0 0 600 800 re f Q',
        ]),
      );
      expect(two.notes, contains(contains('drawn over text')));
      await expectLater(
        readPdf(pdfPages(['$letters Q'])),
        refused('all text of the PDF'),
      );
    });

    test('many boxes in one path, and a closed one', () async {
      // More than a hundred: nobody looks at each, but the page is named.
      final many = [
        for (var i = 0; i < 101; i++) '${45 + i % 10 * 10} 695 8 15 re ',
      ].join();
      var text = await readPdf(pdfPages(['${at(50, 700, '古い電話')}$many f']));
      expect(text.pages.single.lines, ['古い電話']);
      expect(text.notes, [contains('drawn over text')]);
      // Closing a box again changes nothing: it covers the text.
      text = await readPdf(
        pdfPages([
          '${at(50, 720, '本文')}${at(50, 700, '古い電話')}'
              '45 695 100 20 re h f',
        ]),
      );
      expect(text.pages.single.lines, ['本文']);
      expect(text.notes, [contains('was left out')]);
    });

    test('a page without text to see, and a round box on text', () async {
      final text = await readPdf(
        pdfPages([
          '${at(50, 700, '定員500人')}'
              '45 695 m 145 695 l 150 695 150 715 145 715 c 45 715 l f\n',
          'q 0 0 10 10 re W n ${at(50, 700, '切れた')}Q',
        ]),
      );
      expect(text.pages.single.lines, ['定員500人']);
      expect(text.notes, [
        startsWith('page 2: left out, all text is cut off'),
        startsWith('page 1: something is drawn over text'),
      ]);
    });

    test('a page with very many boxes is read', () async {
      final text = await readPdf(
        pdfPages([
          at(50, 750, '避難所') +
              [
                for (var i = 0; i < 21000; i++)
                  '${i % 100 * 5} ${i ~/ 100 * 3} 3 3 re f\n',
              ].join(),
        ]),
      );
      expect(text.pages.single.lines, ['避難所']);
      expect(text.notes.single, contains('drawn over text'));
    });

    test('lines of a cell are never joined silently', () async {
      Future<PdfText> cells(List<(int, String)> a, List<(int, String)> b) =>
          readPdf(
            pdfPages([
              [
                for (final y in [700, 600]) rule(50, y, 350, y),
                for (final x in [50, 200, 350]) rule(x, 600, x, 700),
                for (final (y, t) in a) at(55, y, t),
                for (final (y, t) in b) at(205, y, t),
              ].join(),
            ]),
          );
      // Only one row has a number.
      var text = await cells([(680, '東小学校'), (640, '西小学校')], [(680, '１２０人')]);
      expect(text.pages.single.lines, ['東小学校 / 西小学校 | １２０人']);
      expect(text.notes.single, contains('several rows'));
      // Lines that fill the cell.
      text = await cells(
        [(680, '第一東部小学校体育館前広場'), (640, '第二西部中学校体育館前広場')],
        [(680, '東町一丁目'), (640, '西町三丁目')],
      );
      expect(text.pages.single.lines, [
        '第一東部小学校体育館前広場 / 第二西部中学校体育館前広場 | 東町一丁目 / 西町三丁目',
      ]);
      expect(text.notes.single, contains('several rows'));
      // The number stands between them: one school or two, nobody can tell.
      text = await cells([(660, '東小学校'), (640, '西小学校')], [(650, '１２０人')]);
      expect(text.pages.single.lines, ['東小学校 / 西小学校 | １２０人']);
      expect(text.notes.single, contains('several rows'));
      // Sentences are no exception: the line above can be another entry.
      for (final (a, b) in [
        ('第一東部小学校体育館前広場', '西公民館（1、2階）'),
        ('大雨のとき、川の近くには行', 'かないでください。'),
      ]) {
        text = await cells([(680, a), (640, b)], [(660, '１２０人')]);
        expect(text.pages.single.lines, ['$a / $b | １２０人']);
        expect(text.notes, [contains('one wrapped name or several rows')]);
      }
    });

    test('entries of a list between ruled lines are never joined', () async {
      // Even a sentence, which is joined without the lines.
      const rows = paragraph;
      final text = [
        for (final (i, r) in rows.indexed) at(55, 687 - 18 * i, r),
      ].join();
      final lines = [
        for (var i = 0; i < 5; i++) rule(50, 700 - 18 * i, 400, 700 - 18 * i),
      ].join();
      final sides = [
        for (final x in [50, 400]) rule(x, 628, x, 700),
      ].join();
      for (final (page, reason) in [
        ('$lines$sides$text', 'one column'),
        ('$lines$text', 'only lines between the rows'),
        ('50 628 350 72 re S $text', 'a frame around all'),
        (
          [
            text,
            for (final (i, r) in rows.indexed)
              rule(55, 684 - 18 * i, 55 + 10 * r.length, 684 - 18 * i),
          ].join(),
          'each underlined',
        ),

        (
          '50 628 350 172 re S ${rule(60, 720, 300, 720)}$text',
          'a frame with a shorter line under its heading',
        ),
      ]) {
        final pdf = await readPdf(pdfPages([page]));
        expect(pdf.pages.single.lines, rows, reason: reason);
        expect(pdf.notes, isEmpty, reason: reason);
      }
    });

    test('lines are joined only within a sentence of a printed page', () async {
      // [rows] from top to bottom; an empty one is a gap.
      Future<List<String>> read(List<String> rows, [String drawn = '']) async {
        final text = await readPdf(
          pdfPages([
            '$drawn 0 g ${[for (final (i, r) in rows.indexed) at(55, 687 - 18 * i, r)].join()}',
          ]),
        );
        expect(text.notes, isEmpty);
        return text.pages.single.lines;
      }

      final whole = paragraph.join();
      final [first, second, third, end] = paragraph;
      expect(await read(paragraph), [whole]);
      // Something always follows a comma at the end.
      expect(await read(['持ち物は水と食べ物と懐中電灯、', '薬と現金']), ['持ち物は水と食べ物と懐中電灯、薬と現金']);

      // Lists: nothing is joined.
      const shelters = ['市立第一小学校体育館（洪水は不可）', '中央公民館', '北公園'];
      const bars = '0.8 g 50 681 250 4 re f 50 663 250 4 re f';
      const coloured = '0.9 g 50 682 250 18 re f 0.8 g 50 664 250 18 re f';
      expect(await read(shelters), shelters);
      expect(await read(shelters, bars), shelters);
      expect(await read(shelters, coloured), shelters);
      for (final (reason, rows) in [
        ('a comma in an entry', ['第一東部小学校体育館、校舎と武道館', '西公民館（1、2階）']),
        (
          'short entries of the same length, then a sentence',
          [
            'まず火を消してガスの元栓をしめる',
            '持ち出し袋をせおって外へ出ること',
            'となり近所に声をかけてから逃げる',
            '車は使わないで歩いてください。',
          ],
        ),
        (
          'long entries with the same words, then a sentence',
          [
            '洪水の警報が出たときは第一小学校の体育館へ歩いて逃げることになって',
            '津波の警報が出たときは県立南高校の武道館へ歩いて逃げることになって',
            '地震の警報が出たときは中央公民館の駐車場へ歩いて逃げることになって',
            'くわしくは市役所で聞いてください。',
          ],
        ),
        (
          'lines shorter than on a printed page',
          [for (final l in paragraph.take(3)) l.substring(0, 27), end],
        ),
        ('a comma after a short entry', ['水と食べ物と電灯、', '薬と現金']),
        ('no end of the sentence', [first, second, third, '心です']),
        ('the end after a gap', [first, second, third, '', end]),
        (
          'a sentence only in brackets',
          [first, second, third, 'あおば公園（夜は行けません。）'],
        ),
        ('only two long lines', [first, second, end]),
        (
          'a line longer than the one before',
          [first, second, third, '心だと消防署の人たちがいつも話していますのでぜひそうしてみてくださ。'],
        ),
        (
          'long lines of different lengths',
          [first, end, second.substring(1), '', third.substring(2)],
        ),
        (
          'names with their addresses in brackets',
          [
            'あおばこどもえん（東京都千代田区霞が関一丁目二番三号中央合同庁舎）',
            'ひまわりほいくえん（大阪府大阪市北区中之島一丁目三番二十号別館内）',
            'さくらのもり（北海道札幌市中央区北三条西六丁目一番地本庁舎一階北）',
            'みどりのいえ。',
          ],
        ),
        (
          'the same with a word after the brackets',
          [
            'あおばこどもえん（東京都千代田区霞が関一丁目二番三号中央庁舎）の中',
            'ひまわりほいくえん（大阪府大阪市北区中之島一丁目三番二十号）の一階',
            'さくらのもり（北海道札幌市中央区北三条西六丁目一番地本庁舎）のとこ',
            'みどりのいえ。',
          ],
        ),
        (
          'entries that end with a short note',
          [
            'こどもたちがあそぶひろばのとなりにあるあおばのいえのなか（二階）',
            'ひまわりがたくさんさくおかのうえのほいくえんのにわとへや（東側）',
            'さくらのもりのみずうみのそばにあるおおきなやねのあるいえ（一階）',
            'みどりのいえ。',
          ],
        ),
      ]) {
        expect(await read(rows), [
          for (final r in rows)
            if (r.isNotEmpty) r,
        ], reason: reason);
      }

      // Lines below one that is longer: only the last two can be a sentence.
      final [a, b, c] = [for (final l in paragraph.take(3)) l.substring(0, 32)];
      expect(await read([first, b, c, end, '', a]), [first, b, '$c$end', a]);

      // Entries beside a paragraph, which is still joined.
      final rest = [second, third, end].join();
      for (final (reason, rows, lines) in [
        (
          'names before it',
          ['第一小学校体育館と第二小学校体育館と県立南高校武道館と中央公民館内', second, third, end],
          ['第一小学校体育館と第二小学校体育館と県立南高校武道館と中央公民館内', rest],
        ),
        (
          'names in it',
          [first, '第一小学校体育館と第二小学校体育館と県立南高校武道館と中央公民館内', third, end],
          [first, '第一小学校体育館と第二小学校体育館と県立南高校武道館と中央公民館内', '$third$end'],
        ),
        (
          'a name with a note in brackets',
          ['市立第一小学校体育館（ゆかがぬれているとすべるのできをつけてくだ）', second, third, end],
          ['市立第一小学校体育館（ゆかがぬれているとすべるのできをつけてくだ）', rest],
        ),
        (
          'a sentence that ends in brackets',
          ['雨の日は体育館の二階だけをつかうことになっていま（夜はだめです。）', second, third, end],
          ['雨の日は体育館の二階だけをつかうことになっていま（夜はだめです。）', rest],
        ),
        (
          'entries with the same words',
          [
            ...paragraph,
            '洪水の警報が出たときは第一小学校の体育館へ歩いて逃げることになって',
            '津波の警報が出たときは県立南高校へ。',
          ],
          [whole, '洪水の警報が出たときは第一小学校の体育館へ歩いて逃げることになって', '津波の警報が出たときは県立南高校へ。'],
        ),
      ]) {
        expect(await read(rows), lines, reason: reason);
      }

      // Short lines that end at the same place, such as dates, prove nothing.
      final dates = await readPdf(
        pdfPages([
          [
            for (final y in [750, 735]) at(345, y, '十月一日'),
            at(55, 687, first),
            at(55, 669, end),
          ].join(),
        ]),
      );
      expect(dates.pages.single.lines, ['十月一日', '十月一日', first, end]);
      // Nor do long lines above a short entry that ends there.
      const entry = 'となり近所に声をかけてから外へ逃げる';
      const last = '車は使わないで歩いてください。';
      final entries = await readPdf(
        pdfPages([
          at(55, 750, first) +
              at(55, 720, second) +
              at(205, 650, entry) +
              at(205, 632, last),
        ]),
      );
      expect(entries.pages.single.lines, [first, second, entry, last]);
    });

    test('a line shorter than its cell is not the edge of a row', () async {
      // A table of two columns, [side] wide the first; [open]: no outer sides.
      Future<PdfText> table(
        List<(num, String)> names,
        String extra, {
        num side = 200,
        bool open = false,
      }) => readPdf(
        pdfPages([
          [
            for (final y in [700, 670, 630]) rule(50, y, 350, y),
            for (final x in open ? [side] : [50, side, 350])
              rule(x, 630, x, 700),
            at(55, 680, '避難所'),
            at(side + 5, 680, '電話'),
            for (final (y, n) in names) at(55, y, n),
            at(side + 5, 646, '119'),
            extra,
          ].join(),
        ]),
      );
      const one = [(646, '中央小学校')];
      const two = [(653, '中央小学校'), (638, '体育館')];
      for (final (reason, extra) in [
        ('underlined', rule(55, 644, 105, 644)),
        ('underlined further than the word', rule(55, 644, 140, 644)),
        ('crossed out', rule(55, 650, 105, 650)),
        ('the number underlined', rule(205, 644, 220, 644)),
        ('the heading underlined', rule(55, 678, 85, 678)),
        ('two lines', rule(55, 644, 105, 644) + rule(55, 640, 140, 640)),
      ]) {
        for (final open in [false, true]) {
          final text = await table(one, extra, open: open);
          expect(text.pages.single.lines, [
            '避難所 | 電話',
            '中央小学校 | 119',
          ], reason: reason);
          expect(text.notes, isEmpty, reason: reason);
        }
      }
      // A wrapped name with each line underlined is still one cell, also when
      // the lines nearly fill it.
      final under = rule(55, 651, 105, 651) + rule(55, 636, 85, 636);
      for (final (side, open) in [(200, false), (200, true), (109, false)]) {
        final text = await table(two, under, side: side, open: open);
        expect(text.pages.single.lines, [
          '避難所 | 電話',
          '中央小学校 / 体育館 | 119',
        ], reason: '$side $open');
        expect(text.notes.single, contains('several rows'));
      }
      final longer = await table(two, rule(55, 650, 140, 650), open: true);
      expect(longer.pages.single.lines, contains('中央小学校 / 体育館 | 119'));
      // A line drawn up to the sides, or nearly, divides rows, also when it is
      // as long as the word.
      for (final (side, open, line) in [
        (109, false, rule(50, 650, 109, 650)),
        (109, false, rule(51, 650, 108, 650)),
        (109, false, rule(51, 650, 105, 650)),
        (109, false, rule(55, 650, 108, 650)),
        (105, true, rule(55, 650, 105, 650)),
      ]) {
        final rows = await table(two, line, side: side, open: open);
        expect(rows.pages.single.lines, [
          '避難所 | 電話',
          '中央小学校 | 119',
          '体育館 | 119',
        ], reason: line);
      }
    });

    test('a cell beyond a shorter line keeps its sides', () async {
      Future<PdfText> read(List<String> parts) async =>
          readPdf(pdfPages([parts.join()]));
      // The line between the two names is only as high as the row.
      var text = await read([
        for (final y in [700, 640]) rule(50, y, 350, y),
        rule(60, 670, 280, 670),
        for (final x in [50, 300, 350]) rule(x, 640, x, 700),
        rule(180, 640, 180, 670),
        at(55, 650, '東小学校') + at(185, 650, '西小学校') + at(305, 650, '119'),
      ]);
      expect(text.pages.single.lines, ['東小学校 | 西小学校 | 119']);
      // Lines between the rows that stop before the sides, and an upright line
      // in pieces.
      text = await read([
        for (final y in [700, 640]) rule(50, y, 350, y),
        rule(56, 670, 294, 670),
        for (final x in [50, 300, 350]) rule(x, 640, x, 700),
        rule(180, 640, 180, 668) + rule(180, 672, 180, 700),
        at(55, 680, '東小学校') + at(185, 680, '西小学校') + at(305, 680, '111'),
        at(55, 650, '南小学校') + at(185, 650, '北小学校') + at(305, 650, '119'),
      ]);
      expect(text.pages.single.lines, [
        '東小学校 | 西小学校 | 111',
        '南小学校 | 北小学校 | 119',
      ]);
      // The same upright line in pieces beside a cell with a short line.
      text = await read([
        for (final y in [700, 600]) rule(50, y, 350, y),
        for (final x in [50, 350]) rule(x, 600, x, 700),
        rule(200, 600, 200, 658) + rule(200, 664, 200, 700),
        rule(55, 661, 140, 661) + rule(210, 659, 260, 659),
        at(55, 680, '中央小学校') + at(55, 640, '体育館'),
        at(215, 680, '111') + at(215, 640, '112'),
      ]);
      expect(text.pages.single.lines, ['中央小学校 / 体育館 | 111 / 112']);
      // A line that is an edge for one cell and too short for the next: the
      // name can be in the wrong rows or in none, and the page is named.
      for (final (line, name) in [
        (rule(56, 670, 350, 670), '東小学校'),
        (
          rule(60, 672, 140, 672) + rule(180, 670, 350, 670),
          '東小学校 | 西小学校 | 119',
        ),
      ]) {
        text = await read([
          for (final y in [700, 640]) rule(50, y, 350, y),
          line,
          for (final x in [50, 300, 350]) rule(x, 640, x, 700),
          rule(180, 640, 180, 670),
          at(305, 680, '電話'),
          at(55, 650, '東小学校') + at(185, 650, '西小学校') + at(305, 650, '119'),
        ]);
        expect(text.pages.single.lines, contains(name));
        expect(text.notes.single, contains('columns or a table'));
      }
    });

    test('a line that may divide rows is not passed over', () async {
      const names = ['東小学校', '西小学校', '南小学校'];
      final text = [
        at(55, 680, '避難所') + at(205, 680, '電話'),
        for (final (i, n) in names.indexed)
          at(55, 650 - 30 * i, n) + at(205, 650 - 30 * i, '11$i'),
      ].join();
      final rows = [
        '避難所 | 電話',
        for (final (i, n) in names.indexed) '$n | 11$i',
      ];
      // Lines between the rows from [from] to [to].
      String lines(num from, num to) => [
        for (final y in [670, 640, 610]) rule(from, y, to, y),
      ].join();
      String box(List<num> xs) => [
        for (final y in [700, 580]) rule(xs.first, y, xs.last, y),
        for (final x in xs) rule(x, 580, x, 700),
      ].join();
      for (final (reason, drawn, named) in [
        (
          'a frame around a table without outer sides',
          '30 400 540 370 re S\n${lines(50, 350)}${rule(50, 700, 350, 700)}'
              '${rule(50, 580, 350, 580)}${rule(200, 580, 200, 700)}',
          true,
        ),
        (
          'lines short at both ends',
          box([50, 200, 350]) + lines(56, 344),
          true,
        ),
        (
          'the same in each cell',
          box([50, 200, 350]) + lines(60, 190) + lines(210, 340),
          true,
        ),
        (
          'a short line in each column',
          box([50, 200, 350]) + lines(75, 175) + lines(225, 325),
          true,
        ),
        (
          'a line as long as the text of its row',
          rule(55, 700, 220, 700) +
              rule(55, 580, 220, 580) +
              rule(200, 580, 200, 700) +
              [
                for (final y in [677, 647, 617]) rule(55, y, 220, y),
              ].join(),
          false,
        ),
      ]) {
        final pdf = await readPdf(pdfPages([drawn + text]));
        expect(pdf.pages.single.lines, rows, reason: reason);
        expect(
          pdf.notes,
          named ? [contains('columns or a table')] : isEmpty,
          reason: reason,
        );
      }
      // A line that starts in one column and goes on in the next.
      final half = await readPdf(
        pdfPages([
          '${box([50, 200, 350])}${rule(120, 640, 350, 640)}'
              '${at(125, 680, '東小学校')}${at(205, 680, '111')}'
              '${at(125, 600, '西小学校')}${at(205, 600, '112')}',
        ]),
      );
      expect(half.pages.single.lines, ['東小学校 | 111', '西小学校 | 112']);
      // No outer sides, and lines that do not reach the middle.
      for (final (from, to) in [(190, 210), (160, 240)]) {
        final open = await readPdf(
          pdfPages([
            '${rule(50, 700, 350, 700)}${rule(50, 580, 350, 580)}'
                '${rule(200, 580, 200, 700)}'
                '${rule(50, 660, from, 660)}${rule(to, 660, 350, 660)}'
                '${rule(50, 620, from, 620)}${rule(to, 620, 350, 620)}'
                '${at(55, 680, '東小学校')}${at(250, 680, '111')}'
                '${at(55, 640, '西小学校')}${at(250, 640, '112')}'
                '${at(55, 600, '南小学校')}${at(250, 600, '113')}',
          ]),
        );
        expect(open.pages.single.lines, [
          '東小学校 | 111',
          '西小学校 | 112',
          '南小学校 | 113',
        ], reason: '$from');
      }
      // A line that nearly fills one column, and none in the other.
      final left = await readPdf(
        pdfPages([
          '${box([50, 200, 350])}${rule(60, 640, 190, 640)}'
              '${at(55, 680, '東小学校')}${at(205, 636, '111')}'
              '${at(55, 600, '西小学校')}',
        ]),
      );
      expect(left.pages.single.lines, ['東小学校', '111', '西小学校']);
      // Words that fill their columns, so that the lines between the rows look
      // like underlines; the first row has no number, the second no name.
      for (final (lines, apart) in [
        (rule(56, 686, 100, 686) + rule(112, 686, 144, 686), true),
        // Exactly as long as the words.
        (rule(58, 686, 98, 686) + rule(113, 686, 143, 686), true),
        // Nearer to the words, like an underline: only the note is left.
        (rule(58, 687, 98, 687) + rule(113, 687, 143, 687), false),
        (rule(58, 687, 98, 687), false),
        (rule(58, 686, 98, 686), false),
      ]) {
        final full = await readPdf(
          pdfPages([
            '50 672 100 28 re S\n${rule(106, 672, 106, 700)}$lines'
                '${at(58, 689.5, '東小学校')}${at(113, 675.5, '２２２')}',
          ]),
        );
        if (apart) {
          expect(full.pages.single.lines, ['東小学校', '２２２']);
        } else {
          expect(full.notes.single, contains('columns or a table'));
        }
      }
      // One that nearly reaches the middle is an edge, and nothing is open.
      final near = await readPdf(
        pdfPages([
          '${rule(50, 700, 350, 700)}${rule(50, 580, 350, 580)}'
              '${rule(200, 580, 200, 700)}'
              '${rule(50, 640, 190, 640)}${rule(210, 640, 350, 640)}'
              '${at(55, 680, '東小学校')}${at(215, 680, '111')}'
              '${at(55, 600, '西小学校')}${at(215, 600, '112')}',
        ]),
      );
      expect(near.pages.single.lines, ['東小学校 | 111', '西小学校 | 112']);
      expect(near.notes, isEmpty);
      // Rows filled in different columns are not made one.
      final two = await readPdf(
        pdfPages([
          '${box([50, 200, 350])}${rule(56, 640, 344, 640)}'
              '${at(55, 680, '東小学校')}${at(205, 600, '西小学校は閉鎖')}',
        ]),
      );
      expect(two.pages.single.lines, ['東小学校', '西小学校は閉鎖']);
      // Or the page is named.
      final short = await readPdf(
        pdfPages([
          '${box([50, 200, 350])}${rule(75, 640, 175, 640)}'
              '${at(55, 680, '東小学校')}${at(205, 600, '西小学校は閉鎖')}',
        ]),
      );
      expect(short.notes.single, contains('columns or a table'));
    });

    test('lines between rows that end before the sides stay lines', () async {
      Future<PdfText> table(List<num> uprights, String rest) => readPdf(
        pdfPages([
          [
            '50 620 300 80 re S\n',
            for (final x in uprights) rule(x, 620, x, 700),
            rest,
          ].join(),
        ]),
      );
      const names = ['東小学校', '西小学校', '南小学校', '北小学校'];
      final rows = [
        for (final (i, n) in names.indexed) ...[
          at(65, 686 - 20 * i, n),
          // The second one has no number: it must not get another one.
          if (i != 1) at(255, 686 - 20 * i, '$i$i$i'),
        ],
      ].join();
      for (final (lines, reason) in [
        (
          [
            for (final y in [680, 660, 640]) rule(60, y, 340, y),
          ],
          'one line',
        ),
        (
          [
            for (final y in [680, 660, 640])
              rule(57, y, 243, y) + rule(250, y, 350, y),
          ],
          'a line in each column',
        ),
        (
          [
            for (final y in [680, 660, 640])
              for (var x = 50; x < 350; x += 20) rule(x, y, x + 15, y),
          ],
          'long dashes',
        ),
      ]) {
        final text = await table([250], lines.join() + rows);
        final all = text.pages.single.lines;
        for (final (i, n) in names.indexed) {
          final line = all.singleWhere((l) => l.contains(n), orElse: () => '');
          expect(line, i == 1 ? n : '$n | $i$i$i', reason: reason);
        }
      }
      // A name and a number in different rows, with a line between them that
      // is not under one word.
      for (final (line, reason) in [
        (rule(57, 676, 343, 676), 'longer than the words'),
        (rule(65, 676, 340, 676) + at(320, 678, '備考'), 'words far apart'),
        (rule(65, 670, 105, 670), 'too far below'),
      ]) {
        final text = await table([
          250,
        ], line + at(65, 678, '東小学校') + at(255, 636, '222'));
        final apart = !text.pages.single.lines.join('/').contains('東小学校 | ');
        expect(apart || text.notes.isNotEmpty, isTrue, reason: reason);
      }
    });

    test('text beyond a shorter line does not make a table', () async {
      // An upright line cuts the heading: the frame is no table, however
      // much text with a line under it stands below.
      final row = 'あ' * 26;
      final text = await readPdf(
        pdfPages([
          [
            for (final y in [700, 650, 580]) rule(50, y, 400, y),
            for (final x in [50, 400]) rule(x, 580, x, 700),
            rule(100, 650, 100, 700),
            at(80, 670, '避難所の一覧表'),
            for (var i = 0; i < 4; i++)
              at(60, 635 - 14 * i, row) +
                  rule(60, 633 - 14 * i, 320, 633 - 14 * i),
          ].join(),
        ]),
      );
      expect(text.pages.single.lines, [
        '避難所の一覧表',
        for (var i = 0; i < 4; i++) row,
      ]);
    });

    test('an edge beyond a shorter line does not cut a word', () async {
      final text = await readPdf(
        pdfPages([
          [
            for (final y in [700, 600]) rule(50, y, 350, y),
            for (final x in [50, 200, 350]) rule(x, 600, x, 700),
            // Not under the first character.
            rule(70, 650, 150, 650),
            at(55, 680, '東小学校'),
            at(205, 680, '１２０人'),
            at(160, 620, '市役所の電話番号'),
            // Much other text, so that one cut word is little of it.
            for (var i = 0; i < 9; i++)
              at(205, 690 - 6 * i, '１２３４５６７８９０人', size: 5),
          ].join(),
        ]),
      );
      expect(text.pages.single.lines, contains('市役所の電話番号'));
      expect(text.notes.single, contains('columns or a table'));
    });

    test('a character missing in its row is named', () async {
      final text = await readPdf(
        pdfPages([
          [
            for (final y in [700, 670, 640]) rule(50, y, 350, y),
            for (final x in [50, 200, 350]) rule(x, 640, x, 700),
            at(55, 680, '避難所') + at(205, 680, '電話'),
            at(55, 650, '東小学校') + at(222, 650, '119'),
            at(272, 650, '120'),
            // The number has a frame of its own, beside another one.
            '210 645 40 18 re S\n260 645 40 18 re S\n',
          ].join(),
        ]),
      );
      expect(text.pages.single.lines, ['避難所 | 電話', '東小学校', '119 | 120']);
      expect(text.notes.single, contains('columns or a table'));
    });

    test('a text in a small frame stays in its row', () async {
      const names = ['東小学校', '西小学校', '南小学校'];
      for (final columns in [2, 3, 4]) {
        // Which column has the frames, and how large they are.
        for (var framed = 0; framed < columns; framed++) {
          for (final (width, height) in [(44, 13), (60, 16), (95, 24)]) {
            for (final underlined in [true, false]) {
              String text(int row, int column) =>
                  column == 0 ? names[row] : '$column${row}5';
              final result = await readPdf(
                pdfPages([
                  [
                    for (var r = 0; r < 4; r++)
                      rule(50, 700 - 30 * r, 50 + 110 * columns, 700 - 30 * r),
                    for (var c = 0; c <= columns; c++)
                      rule(50 + 110 * c, 610, 50 + 110 * c, 700),
                    for (var r = 0; r < 3; r++) ...[
                      for (var c = 0; c < columns; c++)
                        at(60 + 110 * c, 682 - 30 * r, text(r, c)),
                      '${57 + 110 * framed} ${680 - 30 * r - (height - 13) / 2} '
                          '$width $height re S\n',
                      if (underlined && framed != 0)
                        rule(60, 680 - 30 * r, 100, 680 - 30 * r),
                    ],
                  ].join(),
                ]),
              );
              final reason = '$columns $framed $width $underlined';
              expect(result.pages.single.lines, [
                for (var r = 0; r < 3; r++)
                  [for (var c = 0; c < columns; c++) text(r, c)].join(' | '),
              ], reason: reason);
              expect(result.notes, isEmpty, reason: reason);
            }
          }
        }
      }
    });

    test('a small frame gives no number to another row', () async {
      const names = ['東小学校', '西小学校', '南小学校', '北小学校'];
      Future<List<String>> read(Set<int> numbers, Set<int> frames) async {
        final result = await readPdf(
          pdfPages([
            [
              for (var r = 0; r <= 4; r++)
                rule(50, 700 - 30 * r, 350, 700 - 30 * r),
              for (final x in [50, 200, 350]) rule(x, 580, x, 700),
              for (final (i, name) in names.indexed) at(55, 682 - 30 * i, name),
              for (final i in numbers) at(215, 682 - 30 * i, '11$i'),
              for (final i in frames) '210 ${677 - 30 * i} 50 18 re S\n',
            ].join(),
          ]),
        );
        return result.pages.single.lines;
      }

      final gap = ['東小学校 | 110', '西小学校', '南小学校 | 112', '北小学校 | 113'];
      expect(await read({0, 2, 3}, {0, 2, 3}), gap);
      // With an empty frame.
      expect(await read({0, 2, 3}, {0, 1, 2, 3}), gap);
      expect(await read({1, 2}, {1, 2}), [
        '東小学校',
        '西小学校 | 111',
        '南小学校 | 112',
        '北小学校',
      ]);
    });

    test('numbers in no cell beside a table are named', () async {
      // The lines between the rows are drawn in each column, and the first and
      // the last row have no number; the numbers in the last or first column.
      for (final (name, can, number) in [(57, 177, 257), (177, 257, 57)]) {
        final result = await readPdf(
          pdfPages([
            [
              for (final y in [700, 620]) rule(50, y, 350, y),
              for (final x in [50, 170, 250, 350]) rule(x, 620, x, 700),
              for (final y in [680, 660, 640])
                for (final (from, to) in [(52, 168), (172, 248), (252, 348)])
                  rule(from, y, to, y),
              for (final (i, text) in [
                '東小学校',
                '西小学校',
                '南小学校',
                '北小学校',
              ].indexed) ...[
                at(name, 686 - 20 * i, text) + at(can, 686 - 20 * i, '可'),
                if (i == 1 || i == 2) at(number, 686 - 20 * i, '11$i'),
              ],
            ].join(),
          ]),
        );
        expect(
          result.notes,
          contains(contains('columns or a table')),
          reason: '$number',
        );
      }
    });

    test('text beside a table with one longer line is not in it', () async {
      for (final (from, to, y, x) in [
        (50, 550, 700, 350),
        (50, 550, 610, 350),
        (50, 550, 670, 350),
        (10, 290, 700, 12),
      ]) {
        final result = await readPdf(
          pdfPages([
            [
              for (final h in [700, 670, 640, 610])
                h == y ? rule(from, h, to, h) : rule(50, h, 290, h),
              for (final v in [50, 170, 290]) rule(v, 610, v, 700),
              for (final (i, name) in ['東小学校', '西小学校', '南小学校'].indexed)
                at(55, 680 - 30 * i, name) + at(175, 680 - 30 * i, '中央町'),
              at(x, 620, '注'),
            ].join(),
          ]),
        );
        expect(result.notes, isEmpty, reason: '$from $to $y');
      }
    });

    test('frames that may be more than a frame stay lines', () async {
      final table = [
        for (final y in [700, 670, 640]) rule(50, y, 350, y),
        for (final x in [50, 200, 350]) rule(x, 640, x, 700),
        at(55, 680, '避難所') + at(205, 680, '電話') + at(55, 650, '東小学校'),
        '${at(222, 650, '119')}210 645 40 18 re S\n',
      ].join();
      expect((await readPdf(pdfPages([table]))).notes, isEmpty);
      // Another line meets the frame.
      for (final line in [
        rule(200, 655, 210, 655),
        rule(250, 655, 350, 655),
        rule(230, 663, 230, 670),
      ]) {
        final result = await readPdf(pdfPages(['$table$line']));
        expect(
          result.notes,
          contains(contains('columns or a table')),
          reason: line,
        );
      }
      // The cell around it has no right side.
      final open = await readPdf(
        pdfPages([table.replaceAll(rule(350, 640, 350, 700), '')]),
      );
      expect(open.notes, contains(contains('columns or a table')));
    });

    test('a word in a small frame is not torn', () async {
      // The line above the frame begins in its middle.
      final result = await readPdf(
        pdfPages([
          [
            for (final y in [730, 640, 610, 580]) rule(50, y, 450, y),
            for (final x in [50, 350, 450]) rule(x, 580, x, 730),
            rule(105, 700, 350, 700),
            for (final (i, name) in ['東小学校', '西小学校'].indexed)
              at(55, 622 - 30 * i, name) + at(360, 622 - 30 * i, '11$i'),
            '80 660 60 18 re S\n${at(90, 665, '避難所長')}${at(360, 665, '119')}',
          ].join(),
        ]),
      );
      expect(result.pages.single.lines, contains('避難所長'));
    });

    test('text in small frames does not speak for a table', () async {
      // A sentence goes through the line in the middle.
      final row = 'あ' * 25;
      final result = await readPdf(
        pdfPages([
          [
            for (var r = 0; r <= 5; r++)
              rule(50, 700 - 30 * r, 350, 700 - 30 * r),
            for (final x in [50, 200, 350]) rule(x, 550, x, 700),
            for (var r = 0; r < 4; r++)
              for (final x in [60, 210])
                '${at(x + 2, 682 - 30 * r, row, size: 5)}'
                    '$x ${677 - 30 * r} 130 18 re S\n',
            at(155, 562, '地震の時は火を消す'),
          ].join(),
        ]),
      );
      expect(result.pages.single.lines, contains('地震の時は火を消す'));
    });

    test('frames in a row may differ a little in height', () async {
      final result = await readPdf(
        pdfPages([
          [
            for (final y in [700, 670, 640]) rule(50, y, 380, y),
            for (final x in [50, 160, 270, 380]) rule(x, 640, x, 700),
            for (final (i, name) in ['東小学校', '西小学校'].indexed) ...[
              at(60, 682 - 30 * i, name) + at(170, 682 - 30 * i, '可'),
              at(280, 682 - 30 * i, '11$i'),
              '56 ${680 - 30 * i} 48 13 re S\n',
              '166 ${679.2 - 30 * i} 20 13 re S\n',
              '276 ${678.4 - 30 * i} 30 13 re S\n',
            ],
          ].join(),
        ]),
      );
      expect(result.pages.single.lines, ['東小学校 | 可 | 110', '西小学校 | 可 | 111']);
      expect(result.notes, isEmpty);
    });

    test(
      'a row with a line around each cell is not joined with others',
      () async {
        const names = ['東小学校', '西小学校', '南小学校'];
        for (final inset in [0, 0.5]) {
          for (final numbers in [
            {0, 1, 2},
            {1},
          ]) {
            final result = await readPdf(
              pdfPages([
                [
                  rule(50, 700, 270, 700) + rule(50, 640, 270, 640),
                  for (final y in [680, 660])
                    rule(52, y, 158, y) + rule(162, y, 268, y),
                  for (final x in [50, 160, 270]) rule(x, 640, x, 700),
                  for (final (i, name) in names.indexed)
                    at(60, 686 - 20 * i, name),
                  for (final i in numbers) at(184, 686 - 20 * i, '1${i}5'),
                  for (final x in [52, 162])
                    '${x + inset} ${660 + inset} ${106 - 2 * inset} '
                        '${20 - 2 * inset} re S\n',
                ].join(),
              ]),
            );
            // The sides of the frames can look like one more, empty column.
            final lines = [
              for (final l in result.pages.single.lines)
                l.replaceAll(' |  | ', ' | '),
            ];
            expect(lines, [
              if (numbers.length == 3) ...[
                '東小学校 | 105',
                '西小学校 | 115',
                '南小学校 | 125',
              ] else ...[
                ...names,
                '115',
              ],
            ], reason: '$inset $numbers');
          }
        }
      },
    );

    test('lines at slightly different heights lose no row', () async {
      final result = await readPdf(
        pdfPages([
          [
            for (final (i, x) in [50, 160, 270].indexed)
              rule(x + 2, 700 - i, x + 108, 700 - i),
            for (final y in [670, 640]) rule(50, y, 380, y),
            for (final x in [50, 160, 270, 380]) rule(x, 640, x, 700),
            at(60, 680, '東小学校') + at(170, 680, '105') + at(280, 680, '可'),
            at(60, 650, '西小学校') + at(170, 650, '115') + at(280, 650, '否'),
          ].join(),
        ]),
      );
      expect(result.pages.single.lines, ['東小学校 | 105 | 可', '西小学校 | 115 | 否']);
    });

    test('a frame on the lines between rows does not join them', () async {
      const names = ['東小学校', '西小学校', '南小学校'];
      // The lines between the rows are drawn in each column.
      String table(Set<int> numbers) => [
        rule(50, 700, 270, 700) + rule(50, 640, 270, 640),
        for (final y in [680, 660]) rule(52, y, 158, y) + rule(162, y, 268, y),
        for (final x in [50, 160, 270]) rule(x, 640, x, 700),
        for (final (i, name) in names.indexed) at(60, 686 - 20 * i, name),
        for (final i in numbers) at(184, 686 - 20 * i, '1${i}5'),
      ].join();
      for (final inset in [0, 0.5, 0.9, 1.5]) {
        final frame =
            '${162 + inset} ${660 + inset} ${106 - 2 * inset} '
            '${20 - 2 * inset} re S\n';
        final all = await readPdf(
          pdfPages([
            table({0, 1, 2}) + frame,
          ]),
        );
        expect(all.pages.single.lines, [
          '東小学校 | 105',
          '西小学校 | 115',
          '南小学校 | 125',
        ], reason: '$inset');
        final one = await readPdf(
          pdfPages([
            table({1}) + frame,
          ]),
        );
        for (final name in ['東小学校', '南小学校']) {
          expect(one.pages.single.lines, contains(name), reason: '$inset');
        }
      }
    });

    test('a frame beside several rows is not given to all of them', () async {
      const names = ['東小学校', '西小学校', '南小学校'];
      // The rows beside it have lines between them, or frames of their own.
      for (final rows in [
        rule(50, 670, 200, 670) + rule(50, 640, 200, 640),
        [
          for (final y in [675, 645, 615]) '53 $y 60 18 re S\n',
        ].join(),
      ]) {
        final result = await readPdf(
          pdfPages([
            [
              rule(50, 700, 350, 700) + rule(50, 610, 350, 610) + rows,
              for (final x in [50, 200, 350]) rule(x, 610, x, 700),
              for (final (i, name) in names.indexed) at(55, 680 - 30 * i, name),
              '${at(215, 650, '119')}210 645 50 18 re S\n',
            ].join(),
          ]),
        );
        expect(result.pages.single.lines, contains('119'), reason: rows);
      }
    });

    test('empty frames in a cell keep a framed text out of it', () async {
      final result = await readPdf(
        pdfPages([
          [
            '47 647 252 56 re S\n',
            for (final (x, y) in [
              (133, 675),
              (50, 650),
              (133, 650),
              (216, 650),
            ])
              '$x $y 80 24 re S\n',
            at(58, 683, '東小学校') + at(224, 683, '205'),
            at(58, 658, '西小学校') + at(224, 658, '215'),
          ].join(),
        ]),
      );
      final lines = result.pages.single.lines;
      expect(lines, hasLength(2));
      expect(lines.first, allOf(startsWith('東小学校'), endsWith('205')));
      expect(lines.last, allOf(startsWith('西小学校'), endsWith('215')));
    });

    test('a frame a little over the edge of its row loses no row', () async {
      for (final frame in ['52 679 106 18', '52 680 106 19']) {
        final result = await readPdf(
          pdfPages([
            [
              for (final y in [700, 680, 660]) rule(50, y, 270, y),
              for (final x in [50, 160, 270]) rule(x, 660, x, 700),
              at(65, 684, '東小学校') + at(181, 686, '105'),
              at(73, 666, '西小学校') + at(182, 666, '115'),
              '$frame re S\n',
            ].join(),
          ]),
        );
        expect(result.pages.single.lines, [
          '東小学校 | 105',
          '西小学校 | 115',
        ], reason: frame);
      }
    });

    test('rows below a table whose lines may divide them are named', () async {
      // The last line of each column nearly fills it.
      final result = await readPdf(
        pdfPages([
          [
            for (final y in [700, 670, 610]) rule(50, y, 350, y),
            for (final x in [50, 200, 350]) rule(x, 610, x, 700),
            rule(60, 640, 190, 640) + rule(210, 640, 340, 640),
            at(55, 680, '避難所') + at(205, 680, '電話'),
            at(55, 650, '東小学校') + at(55, 620, '西小学校'),
          ].join(),
        ]),
      );
      expect(result.notes, contains(contains('columns or a table')));
    });

    test(
      'several small frames in a cell are left as they are, and named',
      () async {
        for (final last in [true, false]) {
          final (a, b) = last ? (55, 205) : (205, 55);
          final result = await readPdf(
            pdfPages([
              [
                for (final y in [700, 670, 640]) rule(50, y, 350, y),
                for (final x in [50, 200, 350]) rule(x, 640, x, 700),
                for (final (i, name) in ['東小学校', '西小学校'].indexed) ...[
                  at(a, 680 - 30 * i, name),
                  at(b + 5, 680 - 30 * i, '11$i') +
                      at(b + 65, 680 - 30 * i, '22$i'),
                  '$b ${676 - 30 * i} 40 16 re S\n',
                  '${b + 60} ${676 - 30 * i} 40 16 re S\n',
                ],
              ].join(),
            ]),
          );
          expect(result.notes, contains(contains('columns or a table')));
        }
      },
    );

    test('tables whose lines do not show the cells are named', () async {
      const names = ['第一東部小学校体育館', '第二西部中学校体育館', '県立南高校武道館前庭'];
      // Upright lines through the names.
      var text = await readPdf(
        pdfPages([
          [
            for (final y in [700, 670, 640, 610]) rule(50, y, 350, y),
            for (final x in [50, 200, 350]) rule(x, 610, x, 700),
            for (final (i, n) in names.indexed) at(150, 680 - 30 * i, n),
            at(300, 680, '１'),
          ].join(),
        ]),
      );
      for (final n in names) {
        expect(text.pages.single.lines.join('/'), contains(n));
      }
      expect(text.notes.single, contains('columns or a table'));

      // Lines only between the rows, the numbers beside wrapped names.
      Future<PdfText> flat(
        List<num> ys,
        String more, {
        String heading = '避難所',
        num x = 205,
      }) => readPdf(
        pdfPages([
          [
            for (final y in ys) rule(50, y, 350, y),
            at(55, 680, heading),
            at(55, 655, '第一小学校'),
            at(x, 648, '119'),
            at(55, 640, '体育館'),
            more,
          ].join(),
        ]),
      );
      text = await flat([700, 670, 630], '');
      expect(text.notes.single, contains('columns or a table'));
      text = await flat([700, 670, 630], '', x: 100);
      expect(text.notes, isEmpty, reason: 'no wide gap');
      // A heading with a gap, and nothing else.
      text = await flat([700, 670, 630], at(205, 680, '電話'), x: 55);
      expect(text.notes.single, contains('columns or a table'));
      // The same, drawn in one go.
      const wide = '避難所　　　　　電話';
      text = await flat([700, 670, 630], '', heading: wide, x: 55);
      expect(text.notes.single, contains('columns or a table'));
      // A line of text with a gap elsewhere is no table.
      for (final (ys, more) in [
        ([700, 670], ''),
        ([700, 300, 200], ''),
        ([800, 670, 630], ''),
        ([700, 670, 630], rule(350, 600, 350, 800)),
      ]) {
        text = await flat(ys, more, heading: wide, x: 55);
        expect(text.notes, isEmpty, reason: '$ys $more');
      }
    });

    test('a table with lines through its words is not joined either', () async {
      final text = await readPdf(
        pdfPages([
          [
            for (final y in [700, 600]) rule(50, y, 350, y),
            for (final x in [50, 200, 350]) rule(x, 600, x, 700),
            at(55, 680, '第一東部小学校体育館前広場の避難場所'),
            at(55, 665, '西公民館'),
            at(205, 640, '１２０人'),
          ].join(),
        ]),
      );
      expect(text.pages.single.lines, contains('西公民館'));
      expect(text.pages.single.lines.join('/'), isNot(contains('所西')));
    });

    test('a word written downwards is joined, and named', () async {
      // One character in each line, beside [rows] ruled rows.
      Future<PdfText> cells(String a, String b, {num gap = 30, int rows = 3}) {
        final low = 700 - 30 * rows;
        final middle = (700 + low) / 2 - 3;
        return readPdf(
          pdfPages([
            [
              for (final y in [700, low]) rule(50, y, 350, y),
              for (var i = 1; i < rows; i++)
                rule(80, 700 - 30 * i, 350, 700 - 30 * i),
              for (final x in [50, 80, 350]) rule(x, low, x, 700),
              at(55, middle + gap / 2, a),
              at(55, middle - gap / 2, b),
              for (var i = 0; i < rows; i++) at(85, 682 - 30 * i, '第$i小学校'),
            ].join(),
          ]),
        );
      }

      for (final (a, b) in [('玉', '津'), ('西', '条'), ('さ', 'く')]) {
        final text = await cells(a, b);
        expect(text.pages.single.lines, [
          for (var i = 0; i < 3; i++) '$a$b | 第$i小学校',
        ]);
        expect(text.notes, [contains('downwards as one word')]);
      }
      // Entries of their own.
      for (final (a, b, gap, rows) in [
        ('可', '否', 30, 3),
        ('有', '無', 30, 3),
        ('東', '西', 30, 3),
        ('洪', '土', 30, 3),
        ('○', '×', 30, 3),
        ('8', '5', 30, 3),
        ('８', '５', 30, 3),
        // One row for each.
        ('玉', '津', 30, 2),
        ('玉', '津', 12, 2),
        // Far apart.
        ('玉', '津', 60, 3),
      ]) {
        final text = await cells(a, b, gap: gap, rows: rows);
        expect(text.pages.single.lines, [
          for (var i = 0; i < rows; i++) '$a / $b | 第$i小学校',
        ]);
        expect(text.notes, [contains('one wrapped name or several rows')]);
      }
    });

    test(
      'rows without a line between them are kept apart, and named',
      () async {
        final text = await readPdf(
          pdfPages([
            [
              for (final y in [700, 600]) rule(50, y, 350, y),
              for (final x in [50, 200, 350]) rule(x, 600, x, 700),
              at(55, 680, '東小学校'),
              at(55, 640, '西小学校'),
              at(205, 680, '１２０'),
              at(205, 640, '８０'),
            ].join(),
          ]),
        );
        expect(text.pages.single.lines, ['東小学校 / 西小学校 | １２０ / ８０']);
        expect(text.notes.single, contains('several rows'));
      },
    );

    test('dotted lines divide rows', () async {
      final text = await readPdf(
        pdfPages([
          [
            for (final y in [700, 600]) rule(50, y, 350, y),
            for (final x in [50, 200, 350]) rule(x, 600, x, 700),
            for (var x = 50; x < 350; x += 6) rule(x, 650, x + 2, 650),
            at(55, 680, '東小学校'),
            at(55, 620, '西小学校'),
            at(205, 685, '１２０'),
            at(205, 665, '３０'),
            at(205, 620, '８０'),
          ].join(),
        ]),
      );
      expect(text.pages.single.lines, ['東小学校 | １２０ / ３０', '西小学校 | ８０']);
    });

    test('notes on top of a page and text on its side are named', () async {
      final pdf = pdfFile([
        latin1.encode('<< /Type /Catalog /Pages 2 0 R >>'),
        latin1.encode('<< /Type /Pages /Count 1 /Kids [3 0 R] >>'),
        latin1.encode(
          '<< /Type /Page /Parent 2 0 R /Contents 4 0 R /Resources '
          '<< /Font << /F1 $mincho >> >> /Annots [<< /Subtype /FreeText '
          '/Contents (CLOSED) >>] >>',
        ),
        pdfStream(
          latin1.encode(
            '${at(50, 700, '東小学校と西小学校')}'
            'BT /F1 10 Tf 0 1 -1 0 40 600 Tm ${utf16Hex('中央')} Tj ET',
          ),
        ),
      ]);
      final text = await readPdf(pdf);
      expect(text.pages.single.lines, ['東小学校と西小学校', '中央']);
      expect(text.notes, [
        contains('notes, stamps'),
        contains('text on its side'),
      ]);
    });

    test('codes of other lengths are not cut at the wrong place', () async {
      Future<PdfText> read(String space, String codes) => readPdf(
        pdfPages(
          ['BT /F1 10 Tf 50 700 Td <$codes> Tj ET'],
          font: mincho
              .replaceFirst('/UniJIS-UTF16-H', '6 0 R')
              .replaceFirst('/Subtype', '/ToUnicode 5 0 R /Subtype'),
          more: [
            pdfStream(
              latin1.encode(
                '1 beginbfrange <3031> <3039> [<6771> <897f> <d842dfb7>] '
                'endbfrange',
              ),
            ),
            pdfStream(
              latin1.encode('1 begincodespacerange $space endcodespacerange'),
            ),
          ],
        ),
      );
      expect((await read('<0000> <ffff>', '303130323033')).pages.single.lines, [
        '東西𠮷',
      ]);
      expect((await read('<00> <ff>', '3031')).pages.single.lines, ['\ufffd']);
      expect((await read('<0000> <ffff>', '303130')).pages.single.lines, [
        '東\ufffd',
      ]);
    });

    test('names of characters, widths, and lists of characters', () async {
      expect(
        await linesOf(
          pdfPages(
            ['BT /F1 10 Tf 50 700 Td <4142438a> Tj 60 0 Td (D) Tj ET'],
            font:
                '<< /Type /Font /Subtype /Type1 /BaseFont /A /FirstChar 65 '
                '/Widths [500 500 500] /Encoding << /BaseEncoding '
                '/MacRomanEncoding /Differences [65 /Euro /uni6771 /b] >> >>',
          ),
        ),
        ['€東bä | D'],
      );
    });

    test('a part that a first look misses is still limited', () async {
      final data = zeros(80 << 20);
      final whole = pdfFile([
        latin1.encode('<< /Type /Catalog /Pages 2 0 R >>'),
        latin1.encode('<< /Type /Pages /Count 1 /Kids [3 0 R] >>'),
        latin1.encode('<< /Type /Page /Parent 2 0 R /Contents 4 0 R >>'),
        pdfStream(data, '/Filter /FlateDecode % /Subtype /Image\n'),
      ]);
      await expectLater(readPdf(whole), refused('holds too much'));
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
            r.add(
              pdfPages([at(50, 750, '# 避難所一覧') + at(50, 700, '#7119'), _table]),
            );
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
          ('1ページ', '# 避難所一覧\n#7119'),
          (
            '2ページ',
            '地区 | 避難所 | 電話 | 収容人数\n'
                '中央 | みなと小学校 / 体育館 | 000-111 | 350\n'
                '中央 | 東公民館 | | 80',
          ),
        ],
      );
      expect(notes.single, contains('page 2: table cells'));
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
