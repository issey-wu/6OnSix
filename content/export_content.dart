// Converts the authoring spreadsheets in content/source/ into the bundled
// app content at assets/content/course.json, and validates them on the way.
//
// Usage:
//   dart run content/export_content.dart          # write course.json
//   dart run content/export_content.dart --check  # fail if it is out of date
import 'dart:convert';
import 'dart:io';

import 'package:six_on_six/core/domain/course.dart' show cardDiagrams;

const _schemaVersion = 2;
const _sourceDir = 'content/source';
const _outputPath = 'assets/content/course.json';
const _types = {'mc', 'tf', 'match', 'zone', 'drag'};
const _tokens = {'S', 'OH1', 'OH2', 'MB1', 'MB2', 'OPP', 'L'};
const _backRow = {5, 6, 1};

void main(List<String> args) {
  final errors = <String>[];
  final units = _readCsv('$_sourceDir/units.csv');
  final lessons = _readCsv('$_sourceDir/lessons.csv');
  final cards = _readCsv('$_sourceDir/cards.csv');
  final questions = _readCsv('$_sourceDir/questions.csv');
  final glossaryFile = File('$_sourceDir/glossary.csv');
  final glossary = glossaryFile.existsSync()
      ? _readCsv(glossaryFile.path)
      : <Map<String, String>>[];

  final unitIds = <String>{};
  for (final u in units) {
    if (!unitIds.add(u['id']!)) errors.add('Duplicate unit id ${u['id']}');
  }
  final lessonIds = <String>{};
  for (final l in lessons) {
    if (!lessonIds.add(l['id']!)) errors.add('Duplicate lesson ${l['id']}');
    if (!unitIds.contains(l['unit'])) {
      errors.add('Lesson ${l['id']} points to missing unit ${l['unit']}');
    }
  }
  for (final c in cards) {
    if (!lessonIds.contains(c['lesson'])) {
      errors.add('Card "${c['title']}" points to missing lesson');
    }
    final diagram = c['diagram']!;
    if (diagram.isNotEmpty) {
      final [kind, ...rest] = diagram.split(':');
      final highlights = cardDiagrams[kind];
      if (highlights == null || !highlights.contains(rest.join(':'))) {
        errors.add('Card "${c['title']}" has an unknown diagram "$diagram"');
      }
    }
  }
  // Questions asked straight after a card must be in that card's lesson.
  final questionLessons = {for (final q in questions) q['id']: q['lesson']};
  for (final c in cards) {
    for (final id in _checks(c)) {
      if (questionLessons[id] != c['lesson']) {
        errors.add('Card "${c['title']}" checks $id, not in its lesson');
      }
    }
  }

  final questionIds = <String>{};
  for (final q in questions) {
    final id = q['id']!;
    String where(String msg) => 'Question $id: $msg';
    if (!questionIds.add(id)) errors.add(where('duplicate id'));
    if (!lessonIds.contains(q['lesson'])) {
      errors.add(where('missing lesson ${q['lesson']}'));
    }
    final type = q['type']!;
    if (!_types.contains(type)) errors.add(where('unknown type "$type"'));
    if (q['prompt']!.isEmpty) errors.add(where('empty prompt'));
    if (q['explanation']!.isEmpty) errors.add(where('missing explanation'));
    if (q['concepts']!.isEmpty) errors.add(where('missing concept tag'));
    final options = _split(q['options']!);
    // Spreadsheet apps save true/false as TRUE/FALSE.
    final answer = type == 'tf' ? q['answer']!.toLowerCase() : q['answer']!;
    switch (type) {
      case 'mc':
        if (options.length < 2 || options.length > 4) {
          errors.add(where('needs 2 to 4 options'));
        }
        if (!options.contains(answer)) {
          errors.add(where('answer is not one of the options'));
        }
      case 'tf':
        if (answer != 'true' && answer != 'false') {
          errors.add(where('answer must be true or false'));
        }
      case 'zone':
        final zone = int.tryParse(answer);
        if (zone == null || zone < 1 || zone > 6) {
          errors.add(where('answer must be a zone from 1 to 6'));
        }
      case 'match':
        if (options.length < 3 || options.length > 5) {
          errors.add(where('needs 3 to 5 pairs'));
        }
        if (options.any((p) => p.split('=').length != 2)) {
          errors.add(where('each pair must look like Left=Right'));
        }
      case 'drag':
        errors.addAll(_dragProblems(options, answer).map(where));
    }
  }

  final termIds = <String>{for (final g in glossary) g['id']!};
  final seenTerms = <String>{};
  for (final g in glossary) {
    final id = g['id']!;
    String where(String msg) => 'Glossary term $id: $msg';
    if (!seenTerms.add(id)) errors.add(where('duplicate id'));
    if (g['term']!.isEmpty) errors.add(where('missing term'));
    if (g['definition']!.isEmpty) errors.add(where('missing definition'));
    for (final related in _split(g['related']!, ',')) {
      if (related == id) errors.add(where('lists itself as related'));
      if (!termIds.contains(related)) {
        errors.add(where('related term "$related" does not exist'));
      }
    }
    final unit = g['unit']!;
    if (unit.isNotEmpty && !unitIds.contains(unit)) {
      errors.add(where('missing unit $unit'));
    }
  }
  for (final id in lessonIds) {
    if (!cards.any((c) => c['lesson'] == id)) {
      errors.add('Lesson $id has no teaching card');
    }
    if (!questions.any((q) => q['lesson'] == id)) {
      errors.add('Lesson $id has no questions');
    }
  }

  if (errors.isNotEmpty) {
    stderr.writeln('Content has ${errors.length} problem(s):');
    for (final e in errors) {
      stderr.writeln('  - $e');
    }
    exit(1);
  }

  final course = <String, Object?>{
    'schemaVersion': _schemaVersion,
    'units': [
      for (final u in units)
        {
          'id': u['id'],
          'title': u['title'],
          'description': u['description'],
          'lessons': [
            for (final l in lessons.where((l) => l['unit'] == u['id']))
              {
                'id': l['id'],
                'title': l['title'],
                'cards': [
                  for (final c in cards.where((c) => c['lesson'] == l['id']))
                    {
                      'title': c['title'],
                      'body': c['body'],
                      if (c['diagram']!.isNotEmpty) 'diagram': c['diagram'],
                      if (_checks(c).isNotEmpty) 'check': _checks(c),
                    },
                ],
                'questions': [
                  for (final q in questions.where(
                    (q) => q['lesson'] == l['id'],
                  ))
                    _question(q),
                ],
              },
          ],
        },
    ],
    'glossary': [
      for (final g in [
        ...glossary,
      ]..sort((a, b) => _sortKey(a['term']!).compareTo(_sortKey(b['term']!))))
        {
          'id': g['id'],
          'term': g['term'],
          'definition': g['definition'],
          if (g['example']!.isNotEmpty) 'example': g['example'],
          'related': _split(g['related']!, ','),
          if (g['unit']!.isNotEmpty) 'unit': g['unit'],
        },
    ],
  };
  final json = '${const JsonEncoder.withIndent('  ').convert(course)}\n';

  final out = File(_outputPath);
  if (args.contains('--check')) {
    if (!out.existsSync() || out.readAsStringSync() != json) {
      stderr.writeln(
        '$_outputPath is out of date. '
        'Run: dart run content/export_content.dart',
      );
      exit(1);
    }
    stdout.writeln('Content OK: ${questions.length} questions.');
    return;
  }
  out
    ..createSync(recursive: true)
    ..writeAsStringSync(json);
  stdout.writeln(
    'Wrote $_outputPath: ${units.length} units, ${lessons.length} lessons, '
    '${questions.length} questions, ${glossary.length} glossary terms.',
  );
}

Map<String, Object?> _question(Map<String, String> q) {
  final type = q['type']!;
  final options = _split(q['options']!);
  return {
    'id': q['id'],
    'type': type,
    'prompt': q['prompt'],
    if (type == 'mc') 'options': options,
    if (type == 'drag') ...{
      'tokens': options,
      'answer': _canonicalPlacements(options, q['answer']!),
    },
    if (type == 'match')
      'pairs': [
        for (final p in options)
          {'left': p.split('=')[0], 'right': p.split('=')[1]},
      ],
    if (type != 'match' && type != 'drag')
      'answer': type == 'tf' ? q['answer']!.toLowerCase() : q['answer'],
    'explanation': q['explanation'],
    'concepts': _split(q['concepts']!, ','),
    if (q['ruleRef']!.isNotEmpty) 'ruleRef': q['ruleRef'],
    if (q['leagueNote']!.isNotEmpty) 'leagueNote': q['leagueNote'],
    if (q['phase']!.isNotEmpty) 'phase': q['phase'],
  };
}

/// Checks a drag-and-drop question: tokens in the options column, and
/// placements like "S=1|OPP=4" in the answer column.
List<String> _dragProblems(List<String> tokens, String answer) {
  final problems = <String>[];
  if (tokens.isEmpty) problems.add('lists no tokens');
  if (tokens.toSet().length != tokens.length) problems.add('repeats a token');
  for (final t in tokens) {
    if (!_tokens.contains(t)) problems.add('unknown token "$t"');
  }
  final placements = _placements(answer);
  if (placements == null) {
    return [...problems, 'answer must look like S=1|OPP=4'];
  }
  if (placements.keys.toSet().difference(tokens.toSet()).isNotEmpty ||
      tokens.toSet().difference(placements.keys.toSet()).isNotEmpty) {
    problems.add('answer must place every token exactly once');
  }
  if (placements.values.any((z) => z < 1 || z > 6)) {
    problems.add('zones must be 1 to 6');
  }
  if (placements.values.toSet().length != placements.length) {
    problems.add('two tokens share a zone');
  }
  final libero = placements['L'];
  if (libero != null && !_backRow.contains(libero)) {
    problems.add('the libero must be in zone 5, 6 or 1');
  }
  return problems;
}

Map<String, int>? _placements(String answer) {
  final result = <String, int>{};
  for (final part in _split(answer)) {
    final pieces = part.split('=');
    final zone = pieces.length == 2 ? int.tryParse(pieces[1].trim()) : null;
    if (zone == null) return null;
    result[pieces[0].trim()] = zone;
  }
  return result;
}

/// The answer in token order, so the app can compare it to the learner's
/// placements as text.
String _canonicalPlacements(List<String> tokens, String answer) {
  final placements = _placements(answer)!;
  return tokens.map((t) => '$t=${placements[t]}').join('|');
}

/// Sorts "Mine!" under M and "5-1" before the letters.
String _sortKey(String term) =>
    term.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

List<String> _split(String value, [String separator = '|']) => value.isEmpty
    ? const []
    : value.split(separator).map((s) => s.trim()).toList();

/// Reads a CSV file (with a header row) into a list of maps.
/// The questions a card asks straight after it, from its `check` column.
List<String> _checks(Map<String, String> card) => [
  for (final id in (card['check'] ?? '').split('|'))
    if (id.trim().isNotEmpty) id.trim(),
];

List<Map<String, String>> _readCsv(String path) {
  var text = File(path).readAsStringSync();
  // Excel can add a byte-order mark at the start of the file.
  if (text.startsWith('\uFEFF')) text = text.substring(1);
  final rows = _parseCsv(text);
  final header = rows.first;
  return [
    for (final row in rows.skip(1))
      if (row.any((cell) => cell.isNotEmpty))
        {
          for (var i = 0; i < header.length; i++)
            header[i]: i < row.length ? _keepUnits(row[i].trim()) : '',
        },
  ];
}

/// Joins a number to its unit with a non-breaking space, so "3 m" never
/// splits across two lines.
String _keepUnits(String text) => text.replaceAllMapped(
  RegExp(r'(\d) (m|cm|kg)\b'),
  (m) => '${m[1]}\u00A0${m[2]}',
);

/// A small CSV parser that handles quoted cells, doubled quotes and line
/// breaks inside quotes, which is what spreadsheet apps export.
List<List<String>> _parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(ch);
      }
    } else if (ch == '"') {
      inQuotes = true;
    } else if (ch == ',') {
      row.add(cell.toString());
      cell.clear();
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(cell.toString());
      cell.clear();
      rows.add(row);
      row = <String>[];
    } else {
      cell.write(ch);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }
  return rows;
}
