import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/features/creators/creator_launcher.dart';
import 'package:pyre/models/models.dart';

void main() {
  test('la proyección del personaje conserva el documento y sus recursos', () {
    final profile = <String, dynamic>{
      'id': 'c', 'kind': 'char_mujer', 'revision': 1,
      'fields': {
        'identity': {'nombre': 'Ana'},
        'history': {'biografia': 'Historia'},
        'personality': {'descripcion': 'Serena'},
        'messages': {'initial': 'Hola'},
        'extension': {'sin_perdida': 12},
        '__pyre_recursos': {'avatar': 'a', 'galeria': ['b'], 'lorebooks': ['l']},
      },
    };
    final character = projectCharacter(profile);
    expect(character.name, 'Ana');
    expect(character.charType, 'female');
    expect(character.avatar, 'a');
    expect(character.gallery, ['b']);
    expect(character.lorebookIds, ['l']);
    final restored = Character.fromJson(character.toJson());
    expect(characterCreatorProfile(restored)?['fields']['extension']['sin_perdida'], 12);
  });

  test('la proyección de persona conserva los campos al serializar', () {
    final profile = <String, dynamic>{
      'id': 'u', 'kind': 'user_hombre', 'revision': 2,
      'fields': {
        'identidad': {'nombre': 'Luis'},
        'historia_biografia': {'historia_personal': 'Historia'},
        'otra': ['dato'],
        '__pyre_recursos': {'galeria': ['a']},
      },
    };
    final persona = projectPersona(profile);
    final restored = Persona.fromJson(persona.toJson());
    expect(restored.name, 'Luis');
    expect(restored.gallery, ['a']);
    expect(restored.rebuildProfile?['fields']['otra'], ['dato']);
  });
}
