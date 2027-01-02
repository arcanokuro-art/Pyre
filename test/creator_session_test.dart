import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/features/creators/creator_schema.dart';
import 'package:pyre/features/creators/creator_session.dart';

void main() {
  test('el documento conserva campos y metadatos desconocidos en las cuatro variantes', () {
    for (final kind in CreatorKind.values) {
      final profile = <String, dynamic>{
        'id': 'p', 'kind': kind.key, 'revision': 2,
        'fields': {'extension': {'valor': 7}, '__pyre_recursos': {'galeria': ['ref'], 'otro': true}},
      };
      final document = CreatorDocument.fromProfile(profile);
      final next = document.nextProfile(document.fields, document.metadata);
      expect(next['revision'], 3);
      expect(next['kind'], kind.key);
      expect(next['fields']['extension']['valor'], 7);
      expect(next['fields']['__pyre_recursos']['otro'], true);
      expect(next['fields']['__pyre_recursos']['galeria'], ['ref']);
    }
  });

  testWidgets('guarda la sesión mediante el repositorio inyectado', (tester) async {
    final schema = await tester.runAsync(() => CreatorSchema.load(CreatorKind.userHombre));
    Map<String, dynamic>? saved;
    await tester.pumpWidget(MaterialApp(home: CreatorSession(
      document: const CreatorDocument(id: 'p', kind: CreatorKind.userHombre,
        revision: 0, fields: {}, metadata: {}),
      schema: schema,
      save: (profile, revision) async {
        expect(revision, 0);
        saved = profile;
        return profile;
      },
    )));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Prueba');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(saved?['fields']['identidad']['nombre'], 'Prueba');
    expect(saved?['revision'], 1);
    expect(saved?['fields']['identidad']['genero'], 'hombre');
    expect(saved?['fields']['sexualidad_intimidad']['orientacion_sexual'], 'heterosexual');
  });
}
