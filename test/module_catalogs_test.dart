import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/generate_module_catalogs.dart';

/// The hint function and the security rules keep copies of the curriculum.
/// These tests fail when somebody changes a level and forgets the copies.
void main() {
  const fix = 'Run: dart run tool/generate_module_catalogs.dart';

  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('the hint catalog matches the curriculum', () {
    expect(read(hintCatalogPath), buildHintCatalog(), reason: fix);
  });

  test('the module table in firestore.rules matches the curriculum', () {
    final rules = read(rulesPath);
    expect(rules, withModuleTable(rules), reason: fix);
  });
}
