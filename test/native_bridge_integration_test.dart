import 'dart:convert';
import 'dart:io';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/core/bridge/api.dart' as bridge;
import 'package:pyre/core/bridge/frb_generated.dart';
import 'package:pyre/core/native/pyre_memory.dart';
import 'package:pyre/models/models.dart';
import 'package:pyre/services/chat_fingerprint.dart';
import 'package:pyre/services/memory.dart' show findValidCheckpoints;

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
      final messages = [
        Message(id: 'm1', kind: MessageKind.char, variants: ['Hola 🌙', 'Otra']),
        Message(id: 'm2', kind: MessageKind.user, variants: ['Seguimos']),
      ];
      final chat = Chat(id: 'historia', characterIds: const ['p'],
        memoryEnabled: true, messages: messages, memoryCheckpoints: [
          MemoryCheckpoint(id: 'actual', summary: 'Inicio', anchorMessageIdx: 0,
            pathHash: computePathHash(messages, 0), contentHash: computeContentHash(messages, 0)),
          MemoryCheckpoint(id: 'legado', summary: 'Anterior', anchorMessageIdx: 1, pathHash: ''),
          MemoryCheckpoint(id: 'invalido', summary: 'Fuera', anchorMessageIdx: -1, pathHash: ''),
          MemoryCheckpoint(id: 'eliminado', summary: 'Baja', anchorMessageIdx: 0, pathHash: '', deleted: true),
        ]);
      expect((await PyreMemory.validate(chat))!.map((c) => c.id),
        findValidCheckpoints(chat).map((c) => c.id));
      messages.first.selectedVariant = 1;
      expect((await PyreMemory.validate(chat))!.map((c) => c.id), ['legado']);
      messages.first.selectedVariant = 0;
      messages.first.variants[0] = 'Editado';
      expect((await PyreMemory.validate(chat))!.map((c) => c.id), ['legado']);

    } finally {
      RustLib.dispose();
      await directory.delete(recursive: true);
    }
  }, skip: library == null ? 'Requiere la biblioteca Rust compilada.' : null);
}
