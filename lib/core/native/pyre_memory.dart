import 'dart:convert';

import '../../models/models.dart';
import '../bridge/api.dart' as bridge;
import 'pyre_native.dart';

/// Valida los puntos de control del camino activo sin modificar el historial.
/// Un resultado nulo indica que el estado cambió mientras se consultaba el núcleo.
abstract final class PyreMemory {
  static String _key(Map<String, dynamic> c) => jsonEncode([
    c['anchor'], c['path_hash'], c['content_hash'], c['summary'],
  ]);

  static String _messages(Chat chat) => jsonEncode([
    for (final m in chat.messages) {
      'id': m.id, 'kind': m.kind.name, 'selected_variant': m.selectedVariant,
      'greeting_variant': m.greetingVariant, 'text': m.text,
    },
  ]);

  static Map<String, dynamic> _checkpoint(String story, MemoryCheckpoint c) => {
    'story_id': story, 'anchor': c.anchorMessageIdx, 'path_hash': c.pathHash,
    'content_hash': c.contentHash, 'summary': c.summary,
  };

  static Future<List<MemoryCheckpoint>?> validate(Chat chat) async {
    if (!chat.memoryEnabled || chat.memoryCheckpoints.isEmpty) return const [];
    final id = chat.id;
    final messages = _messages(chat);
    final candidates = [
      for (final c in chat.memoryCheckpoints)
        if (!c.deleted && c.anchorMessageIdx >= 0) c,
    ];
    final checkpoints = jsonEncode([
      for (final c in candidates) _checkpoint(id, c),
    ]);
    final result = PyreNative.decodeResult(await bridge.validMemoryJson(
      storyId: id, messages: messages, checkpoints: checkpoints,
    )) as List;
    // Una edición, cambio de variante o borrado concurrente invalida la consulta.
    final current = jsonEncode([
      for (final c in chat.memoryCheckpoints)
        if (!c.deleted && c.anchorMessageIdx >= 0) _checkpoint(chat.id, c),
    ]);
    if (chat.id != id || _messages(chat) != messages || current != checkpoints) {
      return null;
    }
    final keys = {for (final c in result) _key((c as Map).cast<String, dynamic>())};
    return candidates.where((c) => keys.contains(_key(_checkpoint(id, c)))).toList()
      ..sort((a, b) => a.anchorMessageIdx.compareTo(b.anchorMessageIdx));
  }
}
