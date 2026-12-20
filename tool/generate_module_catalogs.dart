import 'dart:convert';
import 'dart:io';

import 'package:ngecode_juh/core/curriculum/curriculum.dart';
import 'package:ngecode_juh/core/curriculum/curriculum_module.dart';
import 'package:ngecode_juh/core/curriculum/language_track.dart';
import 'package:ngecode_juh/core/curriculum/module_config.dart';
import 'package:ngecode_juh/core/curriculum/sql_case_catalog.dart';
import 'package:ngecode_juh/core/social/code_golf.dart';

/// Copies the parts of the curriculum that the server side relies on, so that
/// neither the hint function nor the security rules have to trust what a
/// client says about a module:
///
///  * `functions/src/hint_catalog.json`: objective and context of each module
///  * the module tables in `firestore.rules`: highest score and track
///
/// Run from the repository root after changing the curriculum:
///
///     dart run tool/generate_module_catalogs.dart
///
/// `test/module_catalogs_test.dart` fails while either copy is out of date.
void main() {
  File(hintCatalogPath).writeAsStringSync(buildHintCatalog());
  final rules = File(rulesPath);
  rules.writeAsStringSync(withModuleTable(rules.readAsStringSync()));
  stdout.writeln(
    'Wrote ${Curriculum.modules.length} modules to $hintCatalogPath '
    'and $rulesPath.',
  );
}

const hintCatalogPath = 'functions/src/hint_catalog.json';
const rulesPath = 'firestore.rules';

const _tableStart = '// BEGIN GENERATED MODULE TABLE';
const _tableEnd = '// END GENERATED MODULE TABLE';

String buildHintCatalog() {
  final catalog = {
    for (final module in Curriculum.sortedModules)
      module.id: {
        'kind': _kind(module),
        'title': module.title,
        'objective': module.description,
        'context': _context(module),
      },
  };
  return '${const JsonEncoder.withIndent('  ').convert(catalog)}\n';
}

/// Replaces the generated block in [rules] and leaves the rest untouched.
String withModuleTable(String rules) {
  final text = rules.replaceAll('\r\n', '\n');
  final start = text.indexOf(_tableStart);
  final end = text.indexOf(_tableEnd);
  if (start < 0 || end < start) {
    throw StateError('$rulesPath has no generated module table.');
  }
  final scores = [
    for (final module in Curriculum.sortedModules)
      "        '${module.id}': ${module.xpReward}",
  ].join(',\n');
  final tracks = [
    for (final track in LanguageTrack.values)
      "        '${codeGolfTrackKey(track)}': ["
          "${Curriculum.modulesForTrack(track).map((m) => "'${m.id}'").join(', ')}]",
  ].join(',\n');
  return '${text.substring(0, start)}$_tableStart\n'
      '    // Source: lib/core/curriculum/curriculum.dart. '
      'Do not edit by hand, run\n'
      '    // dart run tool/generate_module_catalogs.dart\n'
      '    function maxScores() {\n'
      '      return {\n'
      '$scores\n'
      '      };\n'
      '    }\n'
      '    function modulesByTrack() {\n'
      '      return {\n'
      '$tracks\n'
      '      };\n'
      '    }\n'
      '    ${text.substring(end)}';
}

String _kind(CurriculumModule module) => switch (module.config) {
  LogicGridConfig() when module.track == LanguageTrack.java => 'java_grid',
  LogicGridConfig() => 'logic_grid',
  SqlTerminalConfig() => 'sql_terminal',
  RocketFlightConfig() => 'rocket_flight',
  CyberSecurityConfig() => 'cybersecurity_room',
  ArduinoSimulatorConfig() => 'arduino_simulator',
};

String _context(CurriculumModule module) => switch (module.config) {
  LogicGridConfig config => _gridContext(config),
  SqlTerminalConfig config => _sqlContext(module, config),
  RocketFlightConfig config =>
    'Target altitude: ${config.targetAltitude} km. '
        'Each throttle(N) climbs N / 5 km.',
  CyberSecurityConfig config => _roomContext(config),
  ArduinoSimulatorConfig config => _labContext(config),
};

String _gridContext(LogicGridConfig config) {
  final lines = [
    'Grid size: ${config.gridSize}x${config.gridSize}. x grows to the right '
        'and y grows downwards.',
    'Start: (${config.playerX}, ${config.playerY}). '
        'Flag: (${config.targetX}, ${config.targetY}).',
    if (config.walls.isNotEmpty)
      'Walls at: ${config.walls.map((w) => '(${w.$1}, ${w.$2})').join(' ')}.',
    if (config.maxMoveCalls != null)
      'The program may contain at most ${config.maxMoveCalls} move calls.',
    if (config.requiredKeyword != null)
      'The program has to use ${config.requiredKeyword}.',
  ];
  return lines.join('\n');
}

String _sqlContext(CurriculumModule module, SqlTerminalConfig config) {
  final caseFile = SqlCaseCatalog.forModule(module);
  if (caseFile.solution == null) {
    return 'Query goal: ${config.instruction}\n'
        'Table ${config.table}: ${config.schema.join(', ')}';
  }
  // A case study is solved by naming the culprit, not by one exact query.
  return [
    'Case: ${caseFile.brief}',
    for (final objective in caseFile.objectives) '- $objective',
    for (final table in caseFile.tables)
      'Table ${table.name}: ${table.columns.join(', ')}',
  ].join('\n');
}

String _roomContext(CyberSecurityConfig config) {
  final room =
      jsonDecode(File(config.roomAsset).readAsStringSync())
          as Map<String, dynamic>;
  return [
    'Topic: ${room['topicTitle']}',
    'Scenario: ${room['scenario']}',
    for (final (index, task) in (room['tasks'] as List).indexed)
      'Task ${index + 1}: ${(task as Map)['prompt']}',
  ].join('\n');
}

String _labContext(ArduinoSimulatorConfig config) => [
  'Instruction: ${config.instruction}',
  if (config.starterSketch != null) 'Sketch:\n${config.starterSketch!.trim()}',
  for (final checkpoint in config.checkpoints)
    'Checkpoint: ${checkpoint.question}',
].join('\n');
