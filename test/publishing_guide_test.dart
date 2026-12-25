import 'dart:io';

import 'package:test/test.dart';

/// The publisher guide exists in English and Japanese. The wording may differ,
/// but not the structure, the commands and the names people type.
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
    expect(ja.names.difference(en.names), isEmpty, reason: 'only in Japanese');
    expect(en.names.difference(ja.names), isEmpty, reason: 'only in English');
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
    final prose = text.replaceAll(fence, '');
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
    names = {
      for (final m in RegExp('`([^`]+)`').allMatches(prose))
        m[1]!.replaceAll(RegExp(r'\s+'), ' '),
    };
    links = {
      for (final m in RegExp(r'https://[^\s)>`]+').allMatches(prose)) m[0]!,
    };
  }

  late final List<String> blocks;
  late final List<int> headings;
  late final List<String> steps;
  late final Set<String> names;
  late final Set<String> links;
}
