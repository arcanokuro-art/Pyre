// Mega-audit 2026-06-05 (H-4): the WARNING dialog shown before a pull is
// applied when the user picked SyncConflictMode.ask and a genuine conflict
// (the same item changed on BOTH devices since the last sync) was detected.
//
// It lists the conflicting items (type + name + which side is newer) and lets
// the user choose, GLOBALLY, to keep This device or take the Other device.
// Dismissing (tapping outside / back) returns null → the engine aborts the
// apply this tick rather than silently last-writer-wins.

import 'package:flutter/material.dart';

import '../services/sync_conflict.dart';
import '../theme.dart';

/// Human label for a conflict's collection kind.
String _kindLabel(String kind) {
  switch (kind) {
    case 'character':
      return 'Personaje';
    case 'persona':
      return 'Perfil';
    case 'chat':
      return 'Conversación';
    case 'preset':
      return 'Preajuste';
    case 'lorebook':
      return 'Libro de conocimientos';
    case 'regexRule':
      return 'Regla de expresión regular';
    case 'folder':
      return 'Carpeta';
    case 'creatorPreset':
      return 'Preajuste de creador';
    default:
      return kind;
  }
}

/// Show the conflict warning. Returns:
///   * `true`  → take the OTHER device (apply incoming),
///   * `false` → keep THIS device (skip incoming),
///   * `null`  → dismissed → caller aborts the apply.
Future<bool?> showSyncConflictDialog(
  BuildContext context,
  List<SyncConflict> conflicts,
) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) {
      return AlertDialog(
        title: const Text('Conflicto de sincronización'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360, maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                conflicts.length == 1
                    ? 'Se modificó un elemento en ambos dispositivos desde la última sincronización. '
                        'Elige qué copia conservar.'
                    : 'Se modificaron ${conflicts.length} elementos en ambos dispositivos desde la última sincronización. '
                        ''
                        'Elige qué copia conservar para todos.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: conflicts.length,
                  itemBuilder: (_, i) {
                    final c = conflicts[i];
                    final name = c.remote.name.isNotEmpty
                        ? c.remote.name
                        : (c.local.name.isNotEmpty ? c.local.name : c.id);
                    final newer = c.remoteIsNewer ? 'Otro dispositivo' : 'Este dispositivo'; // "This device"/"Other device"
                    final deletedNote = c.remote.deleted
                        ? ' · eliminado en el otro dispositivo'
                        : (c.local.deleted ? ' · eliminado en este dispositivo' : '');
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        '• ${_kindLabel(c.kind)}: $name  '
                        '(más reciente: $newer$deletedNote)',
                        style: TextStyle(
                          fontSize: 12,
                          color: EmberColors.textMid,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Conservar este dispositivo'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Usar el otro dispositivo'),
          ),
        ],
      );
    },
  );
}
