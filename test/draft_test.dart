import 'dart:convert';
import 'dart:io';

import 'package:lychnion_studio/lychnion_studio.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

/// Opens every address, https too, as a plain connection to [port] here.
class _PlainConnections extends HttpOverrides {
  _PlainConnections(this.port);
  final int port;
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)
        ..findProxy = ((_) => 'DIRECT')
        ..connectionFactory = (_, _, _) =>
            Socket.startConnect(InternetAddress.loopbackIPv4, port);
}

/// Runs [body] while every address leads to a server here that sends
/// [redirects] (path: location, '' for none) and notes in [seen] what it
/// was asked, with the password it got.
Future<T> _local<T>(
  Map<String, String> redirects,
  List<String> seen,
  Future<T> Function() body,
) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((req) async {
    final r = req.response;
    final path = req.uri.path;
    seen.add('$path ${req.headers.value('authorization') ?? '-'}');
    if (redirects[path] case final to?) {
      r.statusCode = 302;
      if (to.isNotEmpty) r.headers.set('location', to);
      r.write('moved');
    } else {
      r.headers.contentType = ContentType.html;
      r.write('page');
    }
    await r.close();
  });
  try {
    return await HttpOverrides.runWithHttpOverrides(
      body,
      _PlainConnections(server.port),
    );
  } finally {
    await server.close(force: true);
  }
}

const _page = '''
<title>避難</title><body>
<p>トップページ</p><p>防災・安全のページ一覧をここから見ることができます。</p>
<h1>避難所</h1><p>本文へスキップ</p>
<p>市内の小学校と中学校が指定避難所です。場所は防災マップで確認できます。</p>
<h2>川</h2><p>川に近づかない。</p>
<h2>お問い合わせ</h2><p>危機管理課の電話番号は市のホームページの一覧で確認してください。</p>
<h2>備蓄</h2><p>水は一人一日3リットルを目安に、最低3日分を備えてください。</p>
<p>ページの先頭へ</p><h2>関連</h2><p>フッターの長い説明の文章がここに入っています。ご覧ください。</p>
''';

/// A draft of [pages] (`page1`, `page2`, …) and its warnings.
Future<(Map<String, Object?>, List<String>)> _draft({
  SiteRules rules = const SiteRules(),
  List<String> pages = const [_page],
  List<String> area = const [],
  List<String> suggestions = const [],
}) async {
  final warnings = <String>[];
  final d = await makeDraft(
    id: 'x',
    publisher: 'p',
    sources: [for (var i = 1; i <= pages.length; i++) 'page$i'],
    read: (s) async => (
      text: pages[int.parse(s.substring(4)) - 1],
      isHtml: true,
      url: 'https://example.org/$s',
      pdf: null,
    ),
    rules: rules,
    onWarning: warnings.add,
    area: area,
    suggestions: suggestions,
  );
  return (d, warnings);
}

List<Map> _dropped(Map<String, Object?> d) =>
    (d['dropped'] as List? ?? const []).cast<Map>();

List<Object?> _headings(Map<String, Object?> d) => [
  for (final p in (d['passages'] as List).cast<Map>()) p['heading'],
];

Matcher _format(String text) => throwsA(
  isA<FormatException>().having((e) => e.message, 'message', contains(text)),
);

void main() {
  group('redirects', () {
    Matcher refused(String text) => throwsA(
      isA<PageError>().having((e) => e.message, 'message', contains(text)),
    );

    test('from https to http are refused before http is asked', () async {
      final seen = <String>[];
      await _local(
        {'/a': '/b', '/b': 'http://u:pw@plain.example/c'},
        seen,
        () => expectLater(
          readPage('https://city.example/a'),
          refused('from https to http (http://plain.example/c)'),
        ),
      );
      expect(seen, ['/a -', '/b -']);
    });

    test('others are followed, a loop ends', () async {
      final seen = <String>[];
      final redirects = {
        '/a': 'https://city.example/b',
        '/b': '//www.city.example/c?x=1',
        '/loop': '/loop',
        '/none': '',
        '/bad': 'http://[',
        '/nohost': 'https:',
      };
      await _local(redirects, seen, () async {
        final p = await readPage('http://city.example/a');
        expect(p.text, 'page');
        expect(p.url, 'http://city.example/a');
        expect(seen, hasLength(3));
        seen.clear();
        await expectLater(
          readPage('https://city.example/loop'),
          refused('more than 5 redirects'),
        );
        expect(seen, hasLength(6));
        for (final path in ['none', 'bad', 'nohost']) {
          await expectLater(
            readPage('https://city.example/$path'),
            throwsA(isA<PageError>()),
            reason: path,
          );
        }
        // With a password, and not in what is said.
        await expectLater(
          readPage('https://u:pw@city.example/nohost'),
          throwsA(
            isA<PageError>().having(
              (e) => e.message,
              'message',
              startsWith('https://city.example/nohost: redirected'),
            ),
          ),
        );
      });
    });

    test('a password goes only to the same server', () async {
      final seen = <String>[];
      await _local(
        {'/a': '/b', '/b': 'https://other.example/c'},
        seen,
        () => readPage('https://u:pw@city.example/a'),
      );
      expect(seen[0], startsWith('/a Basic '));
      expect(seen[1], startsWith('/b Basic '));
      expect(seen[2], '/c -');
    });
  });

  group('what draft leaves out', () {
    late Directory tmp;
    setUp(() => tmp = Directory.systemTemp.createTempSync('studio'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('short passages are listed, and build ignores them', () async {
      final (d, warnings) = await _draft();
      expect(_headings(d), ['', '避難所', 'お問い合わせ', '備蓄', '関連']);
      expect(_dropped(d), [
        {'source': 'x/s1', 'why': 'short', 'heading': '川', 'text': '川に近づかない。'},
      ]);
      expect(warnings, isEmpty);
      expect(droppedSummary(d), [
        '1 passage under 25 characters, on 1 page',
        '  x/s1: [川] 川に近づかない。',
      ]);
      // Not in the guide: a lost character there does not stop build.
      final moved = Map<String, Object?>.from(_dropped(d).single);
      _dropped(d).single['text'] = '\ue000';
      expect(draftProblems(d), isEmpty);
      // One that people need can be moved as it is.
      (d['passages'] as List).add(moved);
      expect(checkGuide(buildGuide(d, tmp).path).passages, 6);
    });

    test('text around the main part is listed, once for all pages', () async {
      final main =
          '<main><h1>避難所</h1><p>市内の小学校と中学校が指定避難所です。場所は防災マップで確認できます。</p></main>';
      final (d, _) = await _draft(
        pages: [
          '<body><header><p>海辺市</p><nav>メニュー</nav></header>'
              '<div><h2>避難指示を発令中</h2></div>$main'
              '<aside><h2>お知らせ</h2><p>川沿いの地区の人は、今すぐ高い所へ避難してください。</p>'
              '<p hidden>隠れた文</p></aside><footer>海辺市役所</footer></body>',
          '<body><header><p>海辺市</p></header>$main'
              '<aside><h2>お知らせ</h2><p>北小学校は使えません。</p></aside>'
              '<footer>海辺市役所</footer></body>',
        ],
      );
      expect(_headings(d), ['避難所', '避難所']);
      Map<String, Object?> around(int page, String heading, String text) => {
        'source': 'x/s$page',
        'why': 'outside the main part',
        'heading': heading,
        'text': text,
      };
      expect(_dropped(d), [
        around(1, '', '海辺市'),
        around(1, '', '避難指示を発令中'),
        around(1, 'お知らせ', '川沿いの地区の人は、今すぐ高い所へ避難してください。'),
        around(1, '', '海辺市役所'),
        around(2, 'お知らせ', '北小学校は使えません。'),
        around(2, '', '海辺市役所'), // after something new
      ]);
      expect(droppedSummary(d, max: 4), [
        'outside the main part: 6 lines, repeated blocks once',
        '  outside the main part, the longest lines:',
        '  x/s1: [お知らせ] 川沿いの地区の人は、今すぐ高い所へ避難してください。',
        '  x/s2: [お知らせ] 北小学校は使えません。',
        '  … and 3 more',
      ]);
      expect(droppedSummary(d), contains('  outside the main part:'));
    });

    test('without a main part, its header and footer are listed', () {
      final t = pageText(
        '<body><header><p>避難指示を発令中</p></header><p>本文</p>'
        '<footer>海辺市役所</footer></body>',
      );
      expect(cleanLines(t.text), ['本文']);
      expect(t.outside.expand(cleanLines), ['避難指示を発令中', '海辺市役所']);
      // Unclosed headers, as in broken pages: each text once.
      final many = pageText('<header><p>あいうえお</p>' * 2000);
      expect(many.outside.expand(cleanLines), hasLength(2000));
      // A page saved while a dialog was open.
      final dialog = pageText(
        '<body aria-hidden="true"><header><p>避難指示</p></header><p>本文</p>',
      );
      expect(dialog.outside.expand(cleanLines), ['避難指示']);
      // Everything is the main part.
      expect(pageText('<html role="main"><p>本文</p>').outside, isEmpty);
    });

    test('a page made to take hours is stopped, naming the page', () async {
      // 200,000 levels: more than a minute in the html package.
      final deep = '<div>' * 200000;
      final watch = Stopwatch()..start();
      await expectLater(
        makeDraft(
          id: 'x',
          publisher: 'p',
          sources: ['page1'],
          read: (s) async => (text: deep, isHtml: true, url: s, pdf: null),
          pageLimits: const PageLimits(time: Duration(seconds: 1)),
        ),
        throwsA(
          isA<PageError>().having(
            (e) => e.message,
            'message',
            allOf(startsWith('page1: '), contains('not read within 1 s')),
          ),
        ),
      );
      expect(watch.elapsed, lessThan(const Duration(seconds: 20)));
    });

    test('an ordinary page is read the same in an isolate', () async {
      final here = pageText(_page);
      final there = await readPageText(_page);
      expect(there.title, here.title);
      expect(there.text, here.text);
      expect(there.outside, here.outside);
      expect(there.markedHidden, isFalse);
    });

    test('a page marked hidden as a whole keeps its main part', () async {
      const inside =
          '><aside><p>お知らせ</p></aside><main><h1>避難所</h1>'
          '<p>市内の小学校と中学校が指定避難所です。場所は防災マップで確認できます。</p>'
          '</main></body>';
      final (plain, _) = await _draft(pages: ['<body$inside']);
      expect(_dropped(plain), hasLength(1));
      for (final page in [
        '<body aria-hidden="true"$inside',
        '<html hidden><body$inside',
      ]) {
        final (d, _) = await _draft(pages: [page]);
        for (final k in ['passages', 'dropped', 'sources']) {
          expect(d[k], plain[k], reason: '$k of $page');
        }
      }
      final (_, warnings) = await _draft(
        pages: ['<body hidden><script>x</script></body>'],
      );
      expect(warnings, [
        'page1: the whole page is marked as hidden',
        'page1: no passages from this page',
      ]);
    });

    test('much text in parts marked hidden is named', () async {
      const text = '<p>市内の小学校と中学校が指定避難所です。場所は防災マップで確認できます。</p>';
      String said(int n) =>
          'page1: $n characters are in parts of the page marked as hidden, and '
          'were left out. If people see them in the browser, copy the whole '
          'text of the page into a UTF-8 text file and give that file instead '
          '(see docs/publishing.md)';
      for (final page in [
        '<body><div aria-hidden="true">$text</div></body>',
        '<body><main hidden>$text</main></body>',
        // Not what is never read, and not twice.
        '<body><div hidden><nav>メニュー</nav><p hidden>${text.substring(3)}'
            '<script>x</script></div></body>',
      ]) {
        final (_, warnings) = await _draft(pages: [page]);
        expect(warnings, [said(35), 'page1: no passages from this page']);
      }
      // The dialog has a passage of its own; a long footer is not read.
      final (d, warnings) = await _draft(
        pages: [
          '<body><main aria-hidden="true">$text$text</main>'
              '<div role="dialog">$text</div>'
              '<footer>${text * 5}</footer></body>',
        ],
      );
      expect(d['passages'], hasLength(1));
      expect(warnings, [said(70)]);
      // Little hidden text, as on most pages: nothing to say.
      for (final page in [
        '<body><p hidden>メニュー</p></body>',
        '<body>$text$text<div hidden>$text</div></body>',
        // A hidden menu of links, such as one for languages.
        '<body>$text<ul hidden>${'<li><a href="/en">English</a></li>' * 99}'
            '</ul></body>',
      ]) {
        final (_, warnings) = await _draft(pages: [page]);
        expect(warnings.where((w) => w.contains('characters')), isEmpty);
      }
    });

    test('many long lines around the main part are listed quickly', () async {
      final (d, _) = await _draft(
        pages: [
          '<main><p>${'あ' * 500000}</p></main>'
              '${[for (var i = 0; i < 1500; i++) '<p>$i${'x' * 1000}</p>'].join()}',
        ],
      );
      final watch = Stopwatch()..start();
      expect(droppedSummary(d), isNotEmpty);
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    });

    test('a page marked hidden as a whole is read and named', () async {
      const text = '<p>市内の小学校と中学校が指定避難所です。場所は防災マップで確認できます。</p>';
      for (final page in [
        '<body aria-hidden="true">$text</body>',
        '<body hidden>$text</body>',
        '<html hidden><body>$text</body></html>',
      ]) {
        final (d, warnings) = await _draft(pages: [page]);
        expect(d['passages'], hasLength(1), reason: page);
        expect(warnings.single, contains('page1: the whole page is marked'));
      }
      final (d, warnings) = await _draft(
        pages: [
          '<body><div hidden>$text</div>$text$text'
              '<math><html aria-hidden="true">隠れた文</html></math></body>',
        ],
      );
      expect(d['passages'], hasLength(1));
      expect('$d', isNot(contains('隠れた文')));
      expect(warnings, isEmpty);
    });

    test('around the main part, no heading or line is lost', () async {
      String page(String aside) =>
          '<body><main><p>市内の小学校と中学校が指定避難所です。場所は防災マップで確認できます。</p>'
          '</main><aside>$aside</aside></body>';
      final (d, _) = await _draft(
        pages: [
          page(
            '<h2>北小学校</h2><p>使えません。</p><h2>南小学校</h2><p>使えません。</p>'
            '<h2>表</h2><table><tr><td>東中学校</td><td>使用不可</td></tr>'
            '<tr><td>西中学校</td><td>使用不可</td></tr></table>',
          ),
          page('<h2>避難指示を発令中</h2><p>使えません。</p><h2>関連リンク</h2>'),
          page('<h2>北小学校</h2><p>使えません。</p>'), // as on the first page
        ],
      );
      expect(
        [for (final e in _dropped(d)) (e['source'], e['heading'], e['text'])],
        [
          ('x/s1', '北小学校', '使えません。'),
          ('x/s1', '南小学校', '使えません。'),
          ('x/s1', '表', '東中学校\n使用不可\n西中学校\n使用不可'),
          ('x/s2', '避難指示を発令中', '使えません。'),
        ],
      );
    });

    test('a place on a later page keeps its status', () async {
      String page(String aside) =>
          '<body><main><p>市内の小学校と中学校が指定避難所です。場所は防災マップで確認できます。</p>'
          '</main><aside>$aside</aside><footer>海辺市役所</footer></body>';
      for (final make in <String Function(String)>[
        (s) => '<section><header><h2>$s</h2></header><p>使えません。</p></section>',
        (s) => '<h2>$s</h2><h3>状況</h3><p>使用不可</p>',
        (s) => '<h2>$s</h2><h3>状況</h3><h4>今日</h4><p>使用不可</p>',
        (s) => '<header><p>$s</p></header><p>使えません。</p>',
      ]) {
        final (d, _) = await _draft(
          pages: [
            for (final s in ['北小学校', '南小学校', '南小学校']) page(make(s)),
          ],
        );
        List<String> on(int n) => [
          for (final e in _dropped(d))
            if (e['source'] == 'x/s$n') '${e['heading']}|${e['text']}',
        ];
        expect(on(2).first, '|南小学校');
        expect(on(2).join(), matches('使えません|使用不可'), reason: make('x'));
        expect(on(3), isEmpty); // the same page again
      }
    });

    test('a line on every page does not fill the screen', () async {
      final (d, _) = await _draft(
        pages: [
          for (var i = 1; i <= 12; i++)
            '<body><main><p>市内の小学校と中学校が指定避難所です。場所は防災マップで確認できます。</p></main>'
                '<footer><p>現在地 $i</p><p>海辺市役所 海辺市中央一丁目一番地一号</p>'
                '${i == 12 ? '<p>北小学校は使えません。</p>' : ''}</footer></body>',
        ],
      );
      expect(droppedSummary(d).join(), contains('北小学校は使えません。'));
    });

    test('rules drop, and say what', () async {
      final (d, warnings) = await _draft(
        rules: SiteRules.parse(
          '{"skip_headings": ["", "お問い合わせ"], '
          '"drop_lines": ["本文へ\u3000スキップ", "本文へスキップ"], '
          '"end_marker": "ページの先頭へ"}',
        ),
      );
      expect(_headings(d), ['避難所', '備蓄']);
      expect(jsonEncode(d['passages']), isNot(contains('スキップ')));
      expect(
        {for (final e in _dropped(d)) e['why']},
        {
          'end_marker "ページの先頭へ"',
          'drop_lines',
          'skip_headings ""',
          'short',
          'skip_headings "お問い合わせ"',
        },
      );
      expect(_dropped(d).first['text'], startsWith('ページの先頭へ\n## 関連\nフッター'));
      expect(warnings, ['drop_lines "本文へ スキップ": matched nothing']);
      // Every line of the page is in the passages or in what was dropped.
      final all = jsonEncode([d['passages'], d['dropped']]);
      for (final l in cleanLines(pageText(_page).text, keepFurniture: true)) {
        if (!l.startsWith(headingMark)) expect(all, contains(l));
      }
    });

    test('a rule that matches nothing is named', () async {
      final (_, warnings) = await _draft(
        rules: SiteRules.parse(
          '{"skip_headings": ["", "地図", "川"], "drop_lines": ["印刷"], '
          '"end_marker": "関連"}',
        ),
        pages: [
          _page,
          '<h1>地震</h1><p>家具の転倒を防ぐため、背の高い家具は壁に固定してください。</p>',
          '<h2>空</h2>',
        ],
      );
      expect(warnings, [
        'page3: no passages from this page',
        'skip_headings "地図": matched nothing',
        'drop_lines "印刷": matched nothing',
        'end_marker "関連": not found in page2',
        'end_marker "関連": not found in page3',
      ]);
    });

    test(
      'an end marker is not found in a fixed line, as in the data tools',
      () {
        final text = '関連リンク\n## 川\n${'あ' * 30}\nページの先頭へ\n## 関連ページ\n一覧';
        RuledPage cut(String m) => ruledPassages(text, SiteRules(endMarker: m));
        expect(cut('関連').passages.single.heading, '川');
        expect(cut('関連').dropped.single.text, '## 関連ページ\n一覧');
        expect(cut('ページの先頭へ').dropped.single.text, startsWith('ページの先頭へ'));
        expect(cut('先頭へ').endFound, isFalse);
      },
    );

    test('warnings do not show a password', () async {
      final warnings = <String>[];
      await makeDraft(
        id: 'x',
        publisher: 'p',
        sources: ['https://u:pw@example.org/'],
        read: (s) async => (text: '', isHtml: true, url: s, pdf: null),
        rules: const SiteRules(endMarker: '関連'),
        onWarning: warnings.add,
      );
      expect(warnings, hasLength(2));
      expect(warnings.join(), isNot(contains('pw')));
    });

    test('a skipped section does not join its neighbours', () {
      final skipped = <(String, String?)>[];
      final short = <String>[];
      final long = 'あ' * 30;
      final ps = passages(
        ['## 一', long, '## 二', 'メニュー', '## 三', '## 一', '短い'],
        skipHeadings: {'二', '三'},
        onSkip: (h, p) => skipped.add((h, p?.text)),
        onShort: (p) => short.add(p.text),
      );
      expect(ps.single.text, long);
      expect(short, ['短い']);
      // "三" has no text under it, but it is there.
      expect(skipped, contains(('二', 'メニュー')));
      expect(skipped, contains(('三', null)));
    });

    test('rules with mistakes are refused', () {
      for (final (json, message) in [
        ('{', 'not JSON'),
        ('[]', 'not a JSON object'),
        ('{"skip_heading": ["a"]}', 'no rule "skip_heading"'),
        ('{"skip_headings": "a"}', 'a list of texts'),
        ('{"drop_lines": [1]}', 'a list of texts'),
        ('{"drop_lines": [" "]}', 'an empty text'),
        ('{"drop_lines": ["## a"]}', 'put it into skip_headings'),
        ('{"skip_headings": ["## a"]}', 'without ##'),
        ('{"end_marker": "\u3000"}', 'not empty'),
        ('{"end_marker": ["a"]}', 'not empty'),
      ]) {
        expect(() => SiteRules.parse(json), _format(message), reason: json);
      }
      expect(SiteRules.parse('{}').endMarker, isNull);
    });

    test('the summary is short and safe for a terminal', () {
      final said = droppedSummary({
        'dropped': [
          for (var i = 0; i < 25; i++)
            {
              'source': 's',
              'why': 'short',
              'heading': '\x1b[2J\u202e\u2028',
              'text': 'あ' * 80,
            },
        ],
      });
      expect(said, hasLength(22));
      expect(said.last, '  … and 5 more');
      expect(said.join(), isNot(matches('[\x1b\u202e\u2028]')));
      expect(said[1], endsWith('${'あ' * 60}…'));
      expect(droppedSummary({}), isEmpty);
    });
  });

  group('area and suggestions', () {
    test('are written as the app and the data tools read them', () async {
      final tmp = Directory.systemTemp.createTempSync('studio');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final (d, _) = await _draft(
        area: ['JP-27', 'JP-28'],
        suggestions: ['避難所は？ '],
      );
      final db = sqlite3.open(buildGuide(d, tmp).path, mode: OpenMode.readOnly);
      final meta = {
        for (final r in db.select('SELECT key, value FROM meta'))
          r['key']: r['value'] as String,
      };
      db.close();
      expect(jsonDecode(meta['area']!), ['JP-27', 'JP-28']);
      expect(jsonDecode(meta['suggestions']!), {
        'ja': [
          {'icon': 'book', 'text': '避難所は？'},
        ],
      });
      expect((await _draft()).$1.keys, isNot(contains('area')));
    });

    test('that the app cannot use are refused', () async {
      for (final (area, questions, message) in [
        (['jp-28'], <String>[], '"jp-28" is not a region code'),
        ([''], <String>[], 'not a region code'),
        (['JP', 'JP'], <String>[], 'twice'),
        (<String>[], [' '], 'without text'),
        (<String>[], ['あ' * 70000], 'cannot read'),
      ]) {
        await expectLater(
          _draft(area: area, suggestions: questions),
          _format(message),
        );
      }
      final (d, _) = await _draft();
      for (final (area, ok) in [
        (['JP'], true),
        ('', true),
        ('JP-28', false),
        (<String>[], false),
        ([28], false),
      ]) {
        d['area'] = area;
        expect(draftProblems(d).isEmpty, ok, reason: '$area');
      }
      d.remove('area');
      d['suggestions'] = {
        'en': [
          {'icon': 'map', 'text': ''},
        ],
      };
      expect(draftProblems(d).single, startsWith('suggestions.en[0]'));
    });
  });
}
