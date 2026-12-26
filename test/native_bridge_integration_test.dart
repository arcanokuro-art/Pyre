import 'dart:convert';
import 'dart:io';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/core/bridge/api.dart' as bridge;
import 'package:pyre/core/bridge/frb_generated.dart';

void main() {
  final library = Platform.environment['PYRE_TEST_NATIVE_LIB'];
  test('puente nativo y revisiones SQLite', () async {
    await RustLib.init(externalLibrary: ExternalLibrary.open(library!));
    final directory = await Directory.systemTemp.createTemp('pyre-bridge-test-');
    try {
      expect(bridge.coreVersion(), isNotEmpty);
      final path = '${directory.path}${Platform.pathSeparator}test.sqlite3';
      final profile = <String, dynamic>{
        'id': 'prueba', 'kind': 'char_hombre', 'revision': 1,
        'fields': {'identidad': {'nombre': 'Prueba'}},
      };
      final saved = jsonDecode(await bridge.saveProfileJson(
        path: path, document: jsonEncode(profile), expectedRevision: BigInt.zero,
      )) as Map<String, dynamic>;
      expect(saved['ok'], true);
      final loaded = jsonDecode(await bridge.loadProfileJson(path: path, id: 'prueba')) as Map<String, dynamic>;
      expect(loaded['data'], profile);
      final conflict = jsonDecode(await bridge.saveProfileJson(
        path: path, document: jsonEncode(profile), expectedRevision: BigInt.zero,
      )) as Map<String, dynamic>;
      expect(conflict['ok'], false);
      expect(conflict['error']['code'], 'revision_desfasada');
    } finally {
      RustLib.dispose();
      await directory.delete(recursive: true);
    }
  }, skip: library == null ? 'Requiere la biblioteca Rust compilada.' : null);
}
