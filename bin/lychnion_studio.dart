import 'dart:convert';
import 'dart:io';

import 'package:lychnion_studio/lychnion_studio.dart';

const _usage = '''
Turns your own web pages into a Lychnion guide.

  lychnion_studio draft --id ID --publisher NAME [--language ja]
                        [--region JP] [--area JP-28,JP-27]
                        [--suggestion QUESTION]... [--rules rules.json]
                        [--out draft.json] [--force] PAGE...
      Reads each PAGE (an http(s) address, or a saved .html, .txt or .pdf
      file; web pages in UTF-8, Shift_JIS or EUC-JP, text files in UTF-8,
      PDFs with text, not scans) and writes a draft: the guide's name,
      notice, sources and passages.
      Check and edit it before you build. An existing draft is not
      replaced unless you add --force. --region: where the guide applies,
      e.g. JP or JP-28 (Hyogo).
      --area: the places the guide is for, for ranking downloads (none:
      anywhere). --suggestion: a first question people can tap; give it
      once for each question. --rules: what to leave out of every page of
      your site (skip_headings, drop_lines, end_marker). What was left out
      is listed under "dropped" in the draft.

  lychnion_studio build DRAFT [--out DIR]
      Writes DIR/<id>.sqlite (default DIR: build) from the draft, and
      checks it.

  lychnion_studio check FILE.sqlite
      Opens a guide file as the app does and says whether the app can use
      it.

Then sign and publish the file in the Lychnion desktop app: Settings,
Publishers, "Publish your own" (see docs/publishing.md).
''';

Future<void> main(List<String> args) async {
  try {
    exitCode = await _run(args);
  } on _Usage catch (e) {
    stderr.writeln('${e.message}\n\n$_usage');
    exitCode = 64;
  } on FileSystemException catch (e) {
    stderr.writeln('${e.path ?? ''}: ${e.osError?.message ?? e.message}');
    exitCode = 1;
  } on Object catch (e) {
    // Anything else: one plain line, no stack trace.
    stderr.writeln('Stopped: $e');
    exitCode = 1;
  }
}

class _Usage implements Exception {
  const _Usage(this.message);
  final String message;
}

Future<int> _run(List<String> args) async {
  if (args.isEmpty || const {'-h', '--help', 'help'}.contains(args.first)) {
    stdout.write(_usage);
    return 0;
  }
  final (options, questions, flags, rest) = _options(args.skip(1).toList());
  final allowed = switch (args.first) {
    'draft' => {
      'id', 'publisher', 'language', 'region', 'area', 'rules', //
      'suggestion', 'out', 'force',
    },
    'build' => {'out'},
    _ => <String>{},
  };
  for (final o in [
    ...options.keys,
    if (questions.isNotEmpty) 'suggestion',
    ...flags,
  ]) {
    if (!allowed.contains(o)) throw _Usage('${args.first}: no option --$o');
  }
  switch (args.first) {
    case 'draft':
      final id = options['id'];
      final publisher = options['publisher'];
      if (id == null || publisher == null || rest.isEmpty) {
        throw const _Usage('draft needs --id, --publisher and pages');
      }
      final Map<String, Object?> draft;
      final notes = <String>[];
      final warnings = <String>[];
      try {
        final rules = switch (options['rules']) {
          final path? => _readRules(path),
          null => const SiteRules(),
        };
        draft = await makeDraft(
          id: id,
          publisher: publisher,
          sources: rest,
          language: options['language'] ?? 'ja',
          region: options['region'] ?? 'JP',
          onNote: notes.add,
          rules: rules,
          onWarning: warnings.add,
          area: [
            if (options['area'] case final a?)
              for (final c in a.split(',')) c.trim(),
          ],
          suggestions: questions,
        );
      } on PageError catch (e) {
        stderr.writeln(e.message);
        return 1;
      } on FormatException catch (e) {
        stderr.writeln(e.message);
        return 1;
      }
      final n = (draft['passages'] as List).length;
      if (n == 0) {
        // No draft to look it up in: say more of it here.
        _sayDropped(draft, warnings, max: 200);
        // A header or menu alone: the text itself was not in the page.
        final onlyOutside = ((draft['dropped'] as List?) ?? const []).every(
          (d) => (d as Map)['why'] == outsideMain,
        );
        stderr.writeln(
          onlyOutside
              ? 'No passages found: the pages may need a browser to show their '
                    'text. Copy the text into a UTF-8 text file and give that '
                    'file instead (see docs/publishing.md). Nothing was '
                    'written.'
              : 'No passages left: everything found was left out, for the '
                    'reasons above. Check your rules, if you gave any, and '
                    'whether the pages need a browser to show their text. If '
                    'people need a short line above, write it as a longer '
                    'sentence into a UTF-8 text file and give that file (see '
                    'docs/publishing.md). Nothing was written.',
        );
        return 1;
      }
      final out = File(options['out'] ?? 'draft.json');
      if (out.existsSync() && !flags.contains('force')) {
        stderr.writeln(
          '${out.path} exists (maybe already reviewed): not replaced. Use '
          'another --out, or add --force to replace it.',
        );
        return 1;
      }
      // Written next to it first: a cut write never leaves half a draft.
      final tmp = File('${out.path}.new')..writeAsStringSync(draftJson(draft));
      tmp.renameSync(out.path);
      final missing = (draft['sources'] as List).cast<Map>().where(
        (s) => (s['url'] as String).isEmpty,
      );
      stdout.writeln(
        'wrote ${out.path}: ${(draft['sources'] as List).length} pages, '
        '$n passages. Check the name, the notice and every passage, then '
        'build it.',
      );
      if (notes.isNotEmpty) {
        stderr.writeln('Compare with the PDF:');
        for (final n in notes) {
          stderr.writeln('  $n');
        }
      }
      _sayDropped(draft, warnings, out: out.path);
      if (questions.length > 3) {
        stderr.writeln('The app shows only the first 3 suggestions.');
      }
      final lost = lostCharacters(draft);
      if (lost.isNotEmpty) {
        stderr.writeln('Fix these too, "build" refuses the draft until then:');
        for (final l in lost.take(20)) {
          stderr.writeln('  $l');
        }
        if (lost.length > 20) {
          stderr.writeln(
            '  … and ${lost.length - 20} more ("build" lists all)',
          );
        }
      }
      if (missing.isNotEmpty) {
        stdout.writeln(
          'Fill in the web address ("url") of: '
          '${missing.map((s) => s['id']).join(', ')} (pages given as files).',
        );
      }
      return 0;
    case 'build':
      if (rest.length != 1) throw const _Usage('build needs one draft');
      final Object? draft;
      try {
        draft = jsonDecode(File(rest.single).readAsStringSync());
      } on FileSystemException catch (e) {
        stderr.writeln('${rest.single}: ${e.osError?.message ?? e.message}');
        return 1;
      } on FormatException catch (e) {
        stderr.writeln('${rest.single}: not JSON (${e.message})');
        return 1;
      }
      if (draft is! Map<String, Object?>) {
        stderr.writeln('${rest.single}: not a draft');
        return 1;
      }
      try {
        final file = buildGuide(draft, Directory(options['out'] ?? 'build'));
        final s = checkGuide(file.path);
        stdout.writeln(
          'wrote ${file.path}: ${s.id} ${s.version}, ${s.passages} '
          'passages from ${s.sources} sources',
        );
        return 0;
      } on BuildError catch (e) {
        stderr.writeln('The draft cannot be built yet:');
        for (final p in e.problems) {
          stderr.writeln('  $p');
        }
        return 1;
      } on GuideProblem catch (e) {
        // A check that failed, or the file could not be written.
        stderr.writeln('Could not build the guide: ${e.message}');
        return 1;
      }
    case 'check':
      if (rest.length != 1) throw const _Usage('check needs one file');
      try {
        final s = checkGuide(rest.single);
        stdout.writeln(
          'ok: ${s.id} ${s.version}, ${s.passages} passages from '
          '${s.sources} sources',
        );
        return 0;
      } on GuideProblem catch (e) {
        stderr.writeln('The app cannot use this guide: ${e.message}');
        return 1;
      }
    default:
      throw _Usage('unknown command: ${args.first}');
  }
}

/// The rules in the file at [path]; a [FormatException] names the file.
SiteRules _readRules(String path) {
  try {
    return SiteRules.parse(File(path).readAsStringSync());
  } on FormatException catch (e) {
    throw FormatException('$path: ${e.message}');
  }
}

/// Says what was left out of [draft] (written to [out], when it was) and
/// what the publisher should look at.
void _sayDropped(
  Map<String, Object?> draft,
  List<String> warnings, {
  String? out,
  int max = 20,
}) {
  final dropped = droppedSummary(draft, max: max);
  if (dropped.isNotEmpty) {
    stderr.writeln(
      'Left out${out == null ? '' : ' (all of it is under "dropped" in $out; '
                'move what people need to "passages")'}:',
    );
    for (final l in dropped) {
      stderr.writeln('  $l');
    }
  }
  if (warnings.isNotEmpty) {
    stderr.writeln('Check:');
    for (final w in warnings) {
      stderr.writeln('  ${printable(w)}');
    }
  }
}

/// `--name value` (or `--name=value`) options, the values of
/// `--suggestion` (the only one that can be given again), `--force`, and
/// the other arguments in order.
(Map<String, String>, List<String>, Set<String>, List<String>) _options(
  List<String> args,
) {
  const known = {
    'id', 'publisher', 'language', 'region', 'area', 'rules', //
    'suggestion', 'out',
  };
  const switches = {'force'};
  final options = <String, String>{};
  final questions = <String>[];
  final flags = <String>{};
  final rest = <String>[];
  for (var i = 0; i < args.length; i++) {
    final a = args[i];
    if (a == '--') {
      rest.addAll(args.skip(i + 1));
      break;
    }
    if (!a.startsWith('--')) {
      rest.add(a);
      continue;
    }
    final eq = a.indexOf('=');
    final name = a.substring(2, eq < 0 ? a.length : eq);
    if (switches.contains(name) && eq < 0) {
      flags.add(name);
      continue;
    }
    if (!known.contains(name)) throw _Usage('unknown option: $a');
    if (options.containsKey(name)) throw _Usage('--$name given twice');
    final String value;
    if (eq >= 0) {
      value = a.substring(eq + 1);
    } else if (i + 1 < args.length) {
      value = args[++i];
    } else {
      throw _Usage('$a needs a value');
    }
    if (name == 'suggestion') {
      questions.add(value);
    } else {
      options[name] = value;
    }
  }
  return (options, questions, flags, rest);
}
