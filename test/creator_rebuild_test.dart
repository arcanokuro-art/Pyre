import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/features/creators/creator_form.dart';
import 'package:pyre/features/creators/creator_repetitions.dart';
import 'package:pyre/features/creators/creator_schema.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('cada variante conserva sus campos estáticos', () async {
    const counts = {
      CreatorKind.charHombre: 85,
      CreatorKind.charMujer: 134,
      CreatorKind.userHombre: 41,
      CreatorKind.userMujer: 89,
    };
    for (final entry in counts.entries) {
      final schema = await CreatorSchema.load(entry.key);
      final fields = [
        for (final section in schema.sections)
          ...(section['fields'] as List).cast<JsonMap>(),
      ];
      expect(fields.length, entry.value);
      expect(fields.map((f) => f['key']).toSet().length, entry.value);
    }
  });

  test('las condiciones usan el estado del perfil', () {
    final data = <String, dynamic>{};
    final field = <String, dynamic>{
      'conditions': [
        {'key': 'sexuality.first_experience.with.type', 'values': ['user']},
      ],
    };
    expect(fieldVisible(field, data), false);
    writePath(data, 'sexuality.first_experience.with.type', 'user');
    expect(fieldVisible(field, data), true);
  });

  testWidgets('editar un perfil conserva datos existentes', (tester) async {
    final schema = await tester.runAsync(() => CreatorSchema.load(CreatorKind.userHombre));
    JsonMap? result;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: UserHombreCreator(
      schema: schema,
      initial: {'extension': {'dato': 'conservar'}},
      onChanged: (data) => result = data,
    ))));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Nombre de prueba');
    expect(readPath(result!, 'identidad.nombre'), 'Nombre de prueba');
    expect(readPath(result!, 'extension.dato'), 'conservar');
  });

  testWidgets('añadir y quitar acontecimientos', (tester) async {
    final data = <String, dynamic>{};
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: RepeatedFields(
        spec: repetitionsFor(CreatorKind.userMujer, 'historia-biografia').single,
        data: data, references: const {}, changed: () {},
      ),
    ))));
    await tester.tap(find.text('Añadir acontecimiento'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Inicio');
    expect(((readPath(data, 'historia_biografia.acontecimientos_importantes') as List).first as Map)['nombre'], 'Inicio');
    await tester.tap(find.byTooltip('Eliminar'));
    await tester.pumpAndSettle();
    expect(readPath(data, 'historia_biografia.acontecimientos_importantes'), isEmpty);
  });
}
