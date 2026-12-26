import 'package:flutter/material.dart';

import '../../models/models.dart' hide CreatorSession;
import '../../state/app_store.dart';
import 'creator_schema.dart';
import 'creator_session.dart';

const _characterProfileKey = 'pyre_rebuild';

JsonMap? characterCreatorProfile(Character character) =>
    (character.extensions[_characterProfileKey] as Map?)?.cast<String, dynamic>();

String _text(JsonMap fields, String path) => readPath(fields, path)?.toString() ?? '';

List<String> _strings(dynamic value) => value is List ? value.whereType<String>().toList() : [];

/// Proyección de los datos usados por la biblioteca y el chat existentes.
/// El documento completo se conserva junto a la proyección.
Character projectCharacter(JsonMap profile, {Character? existing}) {
  final fields = (profile['fields'] as Map).cast<String, dynamic>();
  final media = (fields['__pyre_recursos'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
  final character = existing == null
      ? Character(id: profile['id'] as String, name: '')
      : Character.fromJson(existing.toJson());
  character
    ..name = _text(fields, 'identity.nombre').trim()
    ..charType = profile['kind'] == 'char_mujer' ? 'female' : 'male'
    ..description = _text(fields, 'history.biografia')
    ..personality = _text(fields, 'personality.descripcion')
    ..scenario = _text(fields, 'context.situacion')
    ..firstMes = _text(fields, 'messages.initial')
    ..avatar = media['avatar'] as String?
    ..gallery = _strings(media['galeria'])
    ..lorebookIds = _strings(media['lorebooks'])
    ..createdInPyre = true;
  character.extensions = {...character.extensions, _characterProfileKey: profile};
  return character;
}

Persona projectPersona(JsonMap profile, {Persona? existing}) {
  final fields = (profile['fields'] as Map).cast<String, dynamic>();
  final media = (fields['__pyre_recursos'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
  final persona = existing == null
      ? Persona(id: profile['id'] as String, name: '')
      : Persona.fromJson(existing.toJson());
  persona
    ..name = _text(fields, 'identidad.nombre').trim()
    ..description = _text(fields, 'historia_biografia.historia_personal')
    ..avatar = media['avatar'] as String?
    ..gallery = _strings(media['galeria'])
    ..lorebookIds = _strings(media['lorebooks'])
    ..rebuildProfile = profile;
  return persona;
}

CreatorDocument _document(String id, CreatorKind kind, JsonMap? stored) {
  if (stored != null && stored['id'] == id) return CreatorDocument.fromProfile(stored);
  // Una copia de biblioteca obtiene su propio historial de revisiones.
  if (stored != null) {
    final previous = CreatorDocument.fromProfile(stored);
    return CreatorDocument(id: id, kind: kind, revision: 0,
      fields: previous.fields, metadata: previous.metadata);
  }
  return CreatorDocument(id: id, kind: kind, revision: 0, fields: const {}, metadata: const {});
}

CreatorSession characterSession(AppStore store, CreatorKind kind, {Character? existing}) {
  final id = existing?.id ?? newId('char');
  return CreatorSession(
    document: _document(id, kind, existing == null ? null : characterCreatorProfile(existing)),
    references: {
      'char': {for (final c in store.characters) if (c.id != id) c.id: c.name},
      'user': {for (final p in store.personas) p.id: p.name},
    },
    lorebooks: {for (final book in store.lorebooks) book.id: book.name},
    onSaved: (profile) {
      final character = projectCharacter(profile, existing: existing);
      if (existing == null) {
        store.addCharacter(character);
      } else {
        store.updateCharacter(character);
      }
    },
  );
}

CreatorSession personaSession(AppStore store, CreatorKind kind, {Persona? existing}) {
  final id = existing?.id ?? newId('persona');
  return CreatorSession(
    document: _document(id, kind, existing?.rebuildProfile),
    references: {
      'char': {for (final c in store.characters) c.id: c.name},
      'user': {for (final p in store.personas) if (p.id != id) p.id: p.name},
    },
    lorebooks: {for (final book in store.lorebooks) book.id: book.name},
    onSaved: (profile) {
      final persona = projectPersona(profile, existing: existing);
      if (existing == null) {
        store.addPersona(persona);
      } else {
        store.updatePersona(persona);
      }
      final fields = (profile['fields'] as Map).cast<String, dynamic>();
      final media = fields['__pyre_recursos'] as Map?;
      if (media?['predeterminada'] == true) store.setActivePersona(persona.id);
    },
  );
}

Future<void> openNewCreator(BuildContext context, AppStore store, {required bool user}) async {
  final kind = await showDialog<CreatorKind>(context: context, builder: (dialog) => AlertDialog(
    title: Text(user ? 'Crear usuario' : 'Crear personaje'),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(title: const Text('Hombre'), onTap: () => Navigator.pop(dialog,
        user ? CreatorKind.userHombre : CreatorKind.charHombre)),
      ListTile(title: const Text('Mujer'), onTap: () => Navigator.pop(dialog,
        user ? CreatorKind.userMujer : CreatorKind.charMujer)),
    ]),
  ));
  if (kind == null || !context.mounted) return;
  final session = user ? personaSession(store, kind) : characterSession(store, kind);
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => session));
}
