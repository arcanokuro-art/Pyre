import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/models/models.dart';
import 'package:pyre/services/profile_context.dart';

void main() {
  test('proyecta perfiles activos sin recursos ni campos íntimos', () {
    final character = Character(id: 'c', name: 'Luna', extensions: {
      'pyre_rebuild': {
        'fields': {
          'identity': {'nombre': 'Luna'},
          'personality': {'descripcion': 'Serena'},
          'physical': {'altura': '170', 'orientacion': 'privado'},
          'initial_outfit': {'calzado': 'botas', 'ropa_interior': 'privado'},
          'sexuality': {'detalle': 'privado'},
          '__pyre_recursos': {'avatar': 'privado'},
        },
      },
    });
    final persona = Persona(id: 'u', name: 'Sol', rebuildProfile: {
      'fields': {'identidad': {'nombre': 'Sol'}, 'personalidad': {'descripcion': 'Curiosa'}},
    });
    final text = rebuiltProfileContext([character], [persona]);
    final data = jsonDecode(text.substring(text.indexOf('['))) as List;
    expect(data.length, 2);
    expect(text, contains('Serena'));
    expect(text, contains('Curiosa'));
    expect(text, isNot(contains('privado')));
    expect(text, isNot(contains('__pyre_recursos')));
  });

  test('no altera el contexto de perfiles anteriores sin documento', () {
    expect(rebuiltProfileContext([Character(id: 'c', name: 'Luna')], []), isEmpty);
  });
}
