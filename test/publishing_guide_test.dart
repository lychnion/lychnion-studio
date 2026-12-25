import 'dart:io';

import 'package:test/test.dart';

/// The publisher guide exists in English and Japanese. The wording may differ,
/// but not the structure, the commands and the names people type. A person must
/// still compare the meaning: this only shows that something was left out.
void main() {
  final en = _Guide('docs/publishing.md');
  final ja = _Guide('docs/publishing.ja.md');

  test('both languages have the same headings and steps', () {
    expect(ja.headings, en.headings);
    expect(ja.steps, en.steps);
  });

  test('both languages have the same commands and examples', () {
    // The catalog example has a comment in words.
    String code(String block) => block.replaceAll(
      RegExp(r'… (the list from )?keys\.json( の一覧)? …'),
      '…',
    );
    expect(ja.blocks.map(code), en.blocks.map(code));
    expect(ja.names.keys.toSet(), en.names.keys.toSet());
    // Japanese may repeat a name where English says "it", never leave one out.
    en.names.forEach(
      (name, count) =>
          expect(ja.names[name], greaterThanOrEqualTo(count), reason: name),
    );
  });

  test('no paragraph, point or number is missing', () {
    expect(ja.sections, en.sections);
  });

  test('the key buttons are the right ones', () {
    // As in the app: lib/l10n/app_en.arb and app_ja.arb in lychnion/lychnion.
    const buttons = {
      'Create publisher key': '発行元の鍵を作成',
      'Save a key backup': '鍵のバックアップを保存',
      'Restore from a backup': 'バックアップから復元',
      'Replace the key': '鍵を交換',
      'Revoke the key': '鍵を無効にする',
      'Revoke a lost key from a backup': '紛失した鍵をバックアップから無効にする',
    };
    buttons.forEach((english, japanese) {
      final count = '"$english"'.allMatches(en.prose).length;
      expect(count, greaterThan(0), reason: english);
      expect(
        '「$japanese」'.allMatches(ja.prose).length,
        greaterThanOrEqualTo(count),
        reason: english,
      );
    });
  });

  test('both languages link to the same pages', () {
    expect(ja.links, en.links);
  });
}

class _Guide {
  _Guide(String path) {
    final text = File(path).readAsStringSync().replaceAll('\r\n', '\n');
    final fence = RegExp(r'^ *```.*?^ *```$', multiLine: true, dotAll: true);
    blocks = [
      for (final m in fence.allMatches(text))
        m[0]!.replaceAll(RegExp('^ +', multiLine: true), ''),
    ];
    prose = text
        .replaceAll(fence, '')
        .replaceAll(RegExp(r'(?<=\S)\n *(?=[^\s\d-])'), ' ');
    headings = [
      for (final m in RegExp('^(#+) ', multiLine: true).allMatches(prose))
        m[1]!.length,
    ];
    steps = [
      for (final m in RegExp(
        r'^( *)(\d+)\. ',
        multiLine: true,
      ).allMatches(prose))
        '${m[1]!.length} ${m[2]}',
    ];
    final code = RegExp('`([^`]+)`');
    names = {};
    for (final m in code.allMatches(prose)) {
      names.update(m[1]!, (n) => n + 1, ifAbsent: () => 1);
    }
    int count(String pattern, String text) =>
        RegExp(pattern, multiLine: true).allMatches(text).length;
    sections = [
      for (final part in prose.split(RegExp('^## ', multiLine: true)))
        (
          paragraphs: count(r'\n\s*\n(?=\S| )', part),
          points: count('^ *- ', part),
          bold: count(r'^ *(- |\d+\. )?\*\*', part),
          // From 10 up: smaller ones are often words ("one") in English.
          numbers: ([
            for (final m in RegExp(
              r'(?<![\w.-])\d\d[\d.]*(?![\w-])',
            ).allMatches(part.replaceAll(code, '')))
              m[0]!,
          ]..sort()).join(' '),
        ),
    ];
    links = {
      for (final m in RegExp(r'https://[!-(*-;=?-_a-~]+').allMatches(prose))
        m[0]!,
    };
  }

  late final List<String> blocks;
  late final List<int> headings;
  late final List<String> steps;
  late final String prose;
  late final Map<String, int> names;
  late final List<Object> sections;
  late final Set<String> links;
}
