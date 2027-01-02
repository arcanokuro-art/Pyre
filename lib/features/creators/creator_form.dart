import 'package:flutter/material.dart';

import 'creator_schema.dart';
import 'creator_repetitions.dart';
import 'creator_resources.dart';
import '../../theme.dart';

/// Formulario nativo basado en las claves y opciones de la referencia verificada.
/// Las secciones con recursos y listas se integran mediante [sectionContent].
// Las etiquetas traducidas conservan los valores originales al guardar.
const _fieldLabelsEsMx = <String, String>{
  'Underbust': 'Contorno bajo el busto',
  'Backstory de la primera vez': 'Historia de la primera vez',
  'Panties · Tipo / modelo': 'Pantaletas · Tipo / modelo',
  'Panties · Estilo / acabado': 'Pantaletas · Estilo / acabado',
  'Panties · Tipo de sujeción': 'Pantaletas · Tipo de sujeción',
  'Panties · Color': 'Pantaletas · Color',
  'Panty de bikini · Modelo / tipo': 'Pantaleta de bikini · Modelo / tipo',
  'Panty de bikini · Estilo / acabado': 'Pantaleta de bikini · Estilo / acabado',
  'Panty de bikini · Tipo de sujeción': 'Pantaleta de bikini · Tipo de sujeción',
  'Panty de bikini · Color': 'Pantaleta de bikini · Color',
};
const _optionLabelsEsMx = <String, String>{
  'Balconette': 'Brasier de balconé',
  'Bandeau': 'Banda sin tirantes',
  'Bustier': 'Corpiño ajustado',
  'Crochet': 'Tejido de gancho',
  'Side Part': 'Raya de lado',
  'CEO / Directiva': 'Dirección ejecutiva',
  'BBW': 'Mujer de talla grande',
  'Chat directo': 'Conversación directa',
  'Natural gota': 'Natural en forma de gota',
  'Petite': 'Menuda',
  'Slim': 'Delgada',
  'Fit': 'Atlética',
  'Curvy': 'Con curvas',
  'Thick': 'De complexión robusta',
  'Wispy': 'Fleco ligero',
  'Bralette': 'Brasier tipo bralette',
  'Bro Flow': 'Media melena peinada hacia atrás',
  'Caesar': 'Corte César',
  'Cage': 'Con tiras cruzadas',
  'Cheeky': 'Cobertura parcial',
  'Comb Over': 'Peinado de lado',
  'Crotchless': 'Sin entrepierna',
  'Curtains': 'Fleco de cortina',
  'Demi-cup': 'Media copa',
  'Dreadlocks': 'Rastas',
  'Faux Hawk': 'Cresta suave',
  'French Crop': 'Corte francés corto',
  'G-string': 'Tanga de hilo',
  'Ivy League': 'Corte universitario clásico',
  'Lace': 'Encaje',
  'Longline': 'De banda larga',
  'Man Bun': 'Moño masculino',
  'Messy': 'Despeinado',
  'Mid Fade': 'Degradado medio',
  'Mohawk': 'Cresta',
  'Mullet': 'Corto al frente y largo atrás',
  'Plunge': 'Escote profundo',
  'Pompadour': 'Copete alto',
  'Push-up': 'Con realce',
  'Quarter-cup': 'Cuarto de copa',
  'Quiff': 'Copete levantado',
  'Shag': 'Corte en capas despeinadas',
  'Sheer': 'Transparente',
  'Skin Fade': 'Degradado al ras',
  'Slick Back': 'Peinado hacia atrás',
  'Strappy': 'Con tiras',
  'Taper': 'Desvanecido gradual',
  'Taper Fade': 'Degradado gradual',
  'Triangle': 'Triangular',
  'Two Block': 'Corte en dos bloques',
  'Undercut': 'Corte rebajado',
  'Underwire': 'Con varilla',
  'Unlined': 'Sin relleno',
  'V-string': 'Tanga en V',
  'Dividido / Curtain': 'Dividido / fleco de cortina',
  'Sin panties': 'Sin ropa interior',
  'Panties': 'Pantaletas',
  'High-waisted': 'Cintura alta',
  'Tie-side': 'Lazos laterales',
  'High-leg': 'Corte alto en pierna',
  'Low-rise': 'Cintura baja',
  'French-cut': 'Corte francés',
  'Halter': 'Con tira al cuello',
  'Halter con lazo al cuello y lazo trasero': 'Con lazo al cuello y en la espalda',
  'Buzz cut': 'Corte al ras',
  'Buzz Cut': 'Corte al ras',
  'Bowl cut': 'Corte de tazón',
  'Long Bob': 'Bob largo',
  'Wolf cut': 'Corte lobo',
  'Wolf Cut': 'Corte lobo',
  'Blunt Bob': 'Bob recto',
  'French Bob': 'Bob francés',
  'Italian Bob': 'Bob italiano',
  'Hime cut': 'Corte hime',
  'Octopus cut': 'Corte pulpo',
  'Jellyfish cut': 'Corte medusa',
  'Crew Cut': 'Corte militar corto',
  'Low Fade': 'Degradado bajo',
  'High Fade': 'Degradado alto',
  'Top Knot': 'Moño alto',
};

typedef CreatorSectionContent = Widget Function(String sectionId, JsonMap data, VoidCallback changed);

class CreatorForm extends StatefulWidget {
  final CreatorKind kind;
  final CreatorSchema? schema;
  final JsonMap initial;
  final ValueChanged<JsonMap> onChanged;
  final Map<String, Map<String, String>> references;
  final CreatorSectionContent? sectionContent;
  final Widget? header;
  final Widget? footer;

  const CreatorForm({
    super.key,
    required this.kind,
    this.schema,
    required this.initial,
    required this.onChanged,
    this.references = const {},
    this.sectionContent,
    this.header,
    this.footer,
  });

  @override
  State<CreatorForm> createState() => CreatorFormState();
}

class CreatorFormState extends State<CreatorForm> {
  CreatorSchema? _loadedSchema;
  late final Future<CreatorSchema> _schema =
      (widget.schema == null ? CreatorSchema.load(widget.kind) : Future.value(widget.schema!)).then((schema) {
    for (final section in schema.sections) {
      for (final field in (section['fields'] as List).cast<JsonMap>()) {
        final path = field['key'] as String;
        final options = (field['options'] as List).cast<JsonMap>();
        if (readPath(_data, path) == null && options.isNotEmpty && fieldVisible(field, _data)) {
          writePath(_data, path, field['default'] ?? options.first['value']);
        }
      }
    }
    if (widget.kind == CreatorKind.charHombre || widget.kind == CreatorKind.charMujer) {
      if (readPath(_data, 'bot.reglas_estrictas.sistema') == null) {
        writePath(_data, 'bot.reglas_estrictas.sistema', <String, dynamic>{
          'no_hablar_por_user': true,
          'no_controlar_acciones_user': true,
          'no_describir_pensamientos_user': true,
          'no_hacerse_pasar_por_user': true,
        });
      }
    }
    _loadedSchema = schema;
    return schema;
  });
  late final JsonMap _data = _copy(widget.initial);
  final Map<String, String> _selection = {};

  dynamic _clone(dynamic value) {
    if (value is Map) {
      return <String, dynamic>{for (final entry in value.entries) entry.key as String: _clone(entry.value)};
    }
    if (value is List) return value.map(_clone).toList();
    return value;
  }

  JsonMap _copy(JsonMap value) => _clone(value) as JsonMap;

  /// Valida el esquema completo, incluidas las secciones plegadas.
  String? validateFields() {
    final schema = _loadedSchema;
    if (schema == null) return 'Espera a que cargue el creador.';
    for (final section in schema.sections) {
      for (final field in (section['fields'] as List).cast<JsonMap>()) {
        if (!fieldVisible(field, _data) || field['required'] != true) continue;
        final value = readPath(_data, field['key'] as String);
        if (value == null || (value is String && value.trim().isEmpty)) {
          final label = field['label'] as String;
          return 'Completa «${_fieldLabelsEsMx[label] ?? label}» en ${section['title']}.';
        }
      }
    }
    return null;
  }

  JsonMap snapshot() => _copy(_data);

  void _changed() => widget.onChanged(_copy(_data));

  void _set(String path, String value, {bool rebuild = false}) {
    writePath(_data, path, value);
    if (rebuild) setState(() {});
    _changed();
  }

  List<Map<String, String>> _options(JsonMap field, CreatorSchema schema) {
    final options = (field['options'] as List).cast<JsonMap>()
        .map((o) => Map<String, String>.from(o)).toList();
    final reference = field['reference'] as String?;
    if (reference != null) {
      for (final entry in (widget.references[reference] ?? const <String, String>{}).entries) {
        options.add({'value': entry.key, 'label': entry.value});
      }
    }
    if (field['hairStyle'] == true && schema.hairStyles.isNotEmpty) {
      final key = (field['key'] as String).replaceFirst(RegExp(r'(corte|corte_estilo)$'), 'longitud');
      final length = readPath(_data, key);
      final group = switch (length) {
        'Muy corto' || 'Corto' => 'cortos',
        'Medio' => 'medios',
        'Largo' || 'Muy largo' => 'largos',
        _ => null,
      };
      options.removeWhere((o) => o['value'] != '');
      for (final name in group == null ? ['cortos', 'medios', 'largos'] : [group]) {
        for (final style in (schema.hairStyles[name] as List? ?? const [])) {
          if (!options.any((o) => o['value'] == style)) {
            options.add({'value': style as String, 'label': style});
          }
        }
      }
    }
    return options;
  }

  Widget _field(JsonMap field, CreatorSchema schema) {
    final path = field['key'] as String;
    final rawLabel = field['label'] as String;
    final label = _fieldLabelsEsMx[rawLabel] ?? rawLabel;
    final stored = readPath(_data, path)?.toString() ?? '';
    final fixedOptions = (field['options'] as List).cast<JsonMap>();
    final value = field['type'] == 'fixed' && stored.isNotEmpty && fixedOptions.isNotEmpty
        ? (fixedOptions.where((o) => o['value'] == stored).firstOrNull?['label'] as String? ?? stored)
        : stored;
    if (field['type'] != 'select') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: TextFormField(
          key: ValueKey(path),
          initialValue: value,
          maxLines: field['type'] == 'textarea' ? 4 : 1,
          readOnly: field['type'] == 'fixed' || field['disabled'] == true,
          validator: field['required'] == true
              ? (v) => (v == null || v.trim().isEmpty) ? 'Este campo es obligatorio.' : null
              : null,
          decoration: InputDecoration(labelText: label),
          onChanged: field['type'] == 'fixed' || field['disabled'] == true ? null : (v) => _set(path, v),
        ),
      );
    }
    final options = _options(field, schema);
    final custom = options.where((o) => o['value']!.toLowerCase().startsWith('personaliz')).firstOrNull;
    final known = options.any((o) => o['value'] == value);
    final selected = _selection[path] ?? (known ? value : custom?['value']);
    final validSelection = options.any((o) => o['value'] == selected) ? selected : null;
    final isCustom = custom != null && validSelection == custom['value'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<String>(
            key: ValueKey('$path:$validSelection'),
            initialValue: validSelection ?? (value.isEmpty && options.isNotEmpty ? options.first['value'] : null),
            isExpanded: true,
            validator: field['required'] == true
                ? (v) => (v == null || v.isEmpty) ? 'Este campo es obligatorio.' : null
                : null,
            decoration: InputDecoration(labelText: label),
            items: [
              for (final option in options)
                DropdownMenuItem(value: option['value'], child: Text(((field['reference'] == null ? _optionLabelsEsMx[option['label']] : null) ?? option['label']!), overflow: TextOverflow.ellipsis)),
            ],
            onChanged: field['disabled'] == true ? null : (v) {
              if (v == null) return;
              _selection[path] = v;
              _set(path, v == custom?['value'] ? '' : v, rebuild: true);
            },
          ),
          if (isCustom)
            TextFormField(
              key: ValueKey('custom:$path'),
              initialValue: known ? '' : value,
              decoration: const InputDecoration(hintText: 'Escribe tu opción personalizada…'),
              onChanged: (v) => _set(path, v),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<CreatorSchema>(
    future: _schema,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const Text('No se pudo cargar el creador.');
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final schema = snapshot.data!;
      return Form(child: ListView(
        children: [
          if (widget.header != null) widget.header!,
          for (final section in schema.sections)
            ExpansionTile(
              key: PageStorageKey('${widget.kind.key}:${section['id']}'),
              backgroundColor: EmberColors.bgDeep,
              collapsedBackgroundColor: EmberColors.bgDeep,
              shape: const Border(),
              collapsedShape: const Border(),
              title: Text(section['title'] as String),
              initiallyExpanded: section['id'] == 'perfil',
              childrenPadding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final field in (section['fields'] as List).cast<JsonMap>())
                  if (fieldVisible(field, _data)) _field(field, schema),
                if (section['id'] == 'visuales')
                  CreatorResources(data: _data, changed: () { setState(() {}); _changed(); }),
                for (final spec in repetitionsFor(widget.kind, section['id'] as String))
                  RepeatedFields(
                    spec: spec, data: _data, references: widget.references,
                    changed: () { setState(() {}); _changed(); },
                  ),
                if (widget.sectionContent != null)
                  widget.sectionContent!(section['id'] as String, _data, () {
                    setState(() {});
                    _changed();
                  }),
              ],
            ),
          if (widget.footer != null) widget.footer!,
        ],
      ));
    },
  );
}

// Cada variante conserva su propio esquema.
class CharHombreCreator extends CreatorForm {
  const CharHombreCreator({super.key, required super.initial, required super.onChanged,
    super.references, super.sectionContent, super.schema}) : super(kind: CreatorKind.charHombre);
}
class CharMujerCreator extends CreatorForm {
  const CharMujerCreator({super.key, required super.initial, required super.onChanged,
    super.references, super.sectionContent, super.schema}) : super(kind: CreatorKind.charMujer);
}
class UserHombreCreator extends CreatorForm {
  const UserHombreCreator({super.key, required super.initial, required super.onChanged,
    super.references, super.sectionContent, super.schema}) : super(kind: CreatorKind.userHombre);
}
class UserMujerCreator extends CreatorForm {
  const UserMujerCreator({super.key, required super.initial, required super.onChanged,
    super.references, super.sectionContent, super.schema}) : super(kind: CreatorKind.userMujer);
}
