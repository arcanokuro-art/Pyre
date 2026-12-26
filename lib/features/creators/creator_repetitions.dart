import 'package:flutter/material.dart';

import 'creator_schema.dart';
import 'creator_resources.dart';

class RepeatField {
  final String path;
  final String label;
  final List<String>? options;
  final Map<String, String>? codedOptions;
  final String? reference;
  final bool multiline;
  final bool resource;
  final String? whenPath;
  final String? whenValue;
  final RepeatSpec? nested;
  const RepeatField(this.path, this.label, {this.options, this.codedOptions,
    this.reference, this.multiline = false, this.resource = false, this.whenPath, this.whenValue, this.nested});
}

class RepeatSpec {
  final String path;
  final String title;
  final String addLabel;
  final List<RepeatField> fields;
  final bool strings;
  final String? idPrefix;
  const RepeatSpec(this.path, this.title, this.addLabel, this.fields,
    {this.strings = false, this.idPrefix});
}

const _languages = ['Español','Inglés','Japonés','Italiano','Ruso','Francés','Alemán','Coreano','Chino'];
const _with = {'': 'Sin especificar', 'user': '{{user}}', 'char': 'Otro {{char}}',
  'unregistered': 'Personaje no registrado'};
const _relationTypes = {'': 'Sin especificar', 'pareja': 'Pareja', 'noviazgo': 'Noviazgo',
  'matrimonio': 'Matrimonio', 'compromiso': 'Compromiso', 'relacion_informal': 'Relación informal',
  'amor_no_correspondido': 'Amor no correspondido', 'otro': 'Otro'};
const _bonds = {'': 'Sin especificar', 'sin_relacion_sentimental': 'Sin relación sentimental',
  'pareja': 'Pareja', 'noviazgo': 'Noviazgo', 'matrimonio': 'Matrimonio',
  'expareja': 'Expareja', 'encuentro_casual': 'Encuentro casual', 'otro': 'Otro'};
const _categories = {'family': 'Familia', 'romantic': 'Romántica', 'social': 'Social',
  'professional': 'Profesional', 'conflict': 'Conflicto', 'custom': 'Personalizada'};

List<RepeatSpec> repetitionsFor(CreatorKind kind, String section) {
  final user = kind == CreatorKind.userHombre || kind == CreatorKind.userMujer;
  if (section == 'personalidad') {
    return [RepeatSpec(user ? 'personalidad.rasgos' : 'personality.rasgos',
      user ? 'Rasgos' : 'Rasgos principales', 'Añadir rasgo', const [], strings: true),
      if (!user) const RepeatSpec('history.relaciones_anteriores', 'Relaciones anteriores',
        'Añadir relación anterior', [
          RepeatField('persona.tipo', 'Fue con', codedOptions: _with),
          RepeatField('persona.id', 'Perfil {{user}}', reference: 'user', whenPath: 'persona.tipo', whenValue: 'user'),
          RepeatField('persona.id', '{{char}} vinculado', reference: 'char', whenPath: 'persona.tipo', whenValue: 'char'),
          RepeatField('persona.nombre', 'Nombre', whenPath: 'persona.tipo', whenValue: 'unregistered'),
          RepeatField('tipo_relacion', 'Tipo de relación', codedOptions: _relationTypes),
          RepeatField('tipo_personalizado', 'Especificar tipo de relación', whenPath: 'tipo_relacion', whenValue: 'otro'),
          RepeatField('periodo', 'Duración / periodo'),
          RepeatField('motivo_final', 'Motivo del final'),
          RepeatField('estado_posterior', 'Cómo terminó / estado posterior', multiline: true),
          RepeatField('contexto', 'Contexto / historia de la relación', multiline: true),
        ], idPrefix: 'past_relationship_'),
    ];
  }
  if (user && section == 'ocupacion-actividad') {
    return const [RepeatSpec('ocupaciones_actividades', 'Ocupación / Actividad', 'Añadir ocupación / actividad', [
      RepeatField('ocupacion_profesion', 'Ocupación / profesión'),
      RepeatField('organizacion_institucion', 'Organización / institución'),
      RepeatField('cargo_posicion', 'Cargo / posición'),
      RepeatField('especialidades_habilidades', 'Especialidades / habilidades',
        nested: RepeatSpec('especialidades_habilidades', 'Especialidad / habilidad',
          'Añadir especialidad / habilidad', [], strings: true)),
      RepeatField('detalles', 'Detalles', multiline: true),
    ])];
  }
  if (user && section == 'sexualidad-intimidad') {
    return const [RepeatSpec('sexualidad_intimidad.preferencias_fetiches', 'Preferencia / fetiche',
      'Añadir preferencia / fetiche', [
        RepeatField('tipo', 'Tipo', options: ['Preferencia', 'Fetiche']),
        RepeatField('nombre', 'Nombre'),
        RepeatField('descripcion', 'Descripción / detalles', multiline: true),
      ])];
  }
  if (user && section == 'historia-biografia') {
    return const [RepeatSpec('historia_biografia.acontecimientos_importantes', 'Acontecimiento',
      'Añadir acontecimiento', [
        RepeatField('nombre', 'Nombre / título'),
        RepeatField('descripcion', 'Descripción', multiline: true),
      ])];
  }
  if (!user && section == 'sexualidad') {
    return const [RepeatSpec('sexuality.experiencias_sexuales_anteriores', 'Experiencia anterior',
      'Añadir experiencia anterior', [
        RepeatField('persona.tipo', 'Fue con', codedOptions: _with),
        RepeatField('persona.id', 'Perfil {{user}}', reference: 'user', whenPath: 'persona.tipo', whenValue: 'user'),
        RepeatField('persona.id', '{{char}} vinculado', reference: 'char', whenPath: 'persona.tipo', whenValue: 'char'),
        RepeatField('persona.nombre', 'Nombre', whenPath: 'persona.tipo', whenValue: 'unregistered'),
        RepeatField('tipo_vinculo', 'Tipo de vínculo en ese momento', codedOptions: _bonds),
        RepeatField('vinculo_personalizado', 'Especificar vínculo', whenPath: 'tipo_vinculo', whenValue: 'otro'),
        RepeatField('contexto', 'Contexto / descripción', multiline: true),
      ], idPrefix: 'experience_')];
  }
  if (!user && section == 'relchars') {
    return const [RepeatSpec('relationships.characters', 'Personaje relacionado', 'Añadir personaje relacionado', [
      RepeatField('target_char_id', 'Personaje vinculado', reference: 'char'),
      RepeatField('relations', 'Relaciones', nested: RepeatSpec('relations', 'Vínculo', 'Añadir otro vínculo', [
        RepeatField('category', 'Tipo', codedOptions: _categories),
        RepeatField('char_to_target', '{{char}} → {{target_char}}'),
        RepeatField('target_to_char', '{{target_char}} → {{char}}'),
      ])),
      RepeatField('context', 'Contexto de la relación', multiline: true),
      RepeatField('current_state', 'Estado actual', multiline: true),
    ])];
  }
  if (!user && section == 'mensajes') {
    return const [
      RepeatSpec('messages.alternatives', 'Mensaje alternativo', 'Añadir mensaje', [], strings: true),
      RepeatSpec('messages.example_dialogues', 'Diálogo de ejemplo', 'Añadir diálogo', [
        RepeatField('interlocutor', 'Interlocutor / {{user}}', multiline: true),
        RepeatField('char', 'Respuesta de {{char}}', multiline: true),
      ]),
    ];
  }
  if (!user && section == 'expresion') {
    return const [RepeatSpec('expression.language.secondary', 'Idioma secundario', 'Añadir idioma secundario', [
      RepeatField('idioma', 'Idioma', options: ['', ..._languages]),
      RepeatField('acento', 'Acento'),
      RepeatField('uso', 'Uso', multiline: true),
    ])];
  }
  if (!user && section == 'visuales') {
    return const [RepeatSpec('visual.expressions', 'Expresión', 'Añadir expresión', [
      RepeatField('etiqueta', 'Etiqueta'),
      RepeatField('archivo', 'Imagen', resource: true),
    ])];
  }
  if (!user && section == 'bot') {
    return const [RepeatSpec('bot.reglas_estrictas.personalizadas', 'Regla estricta personalizada',
      'Añadir regla', [], strings: true)];
  }
  return const [];
}

class RepeatedFields extends StatefulWidget {
  final RepeatSpec spec;
  final JsonMap data;
  final Map<String, Map<String, String>> references;
  final VoidCallback changed;
  const RepeatedFields({super.key, required this.spec, required this.data,
    required this.references, required this.changed});

  @override
  State<RepeatedFields> createState() => _RepeatedFieldsState();
}

class _RepeatedFieldsState extends State<RepeatedFields> {
  int _epoch = 0;

  List<dynamic> get _items {
    final existing = readPath(widget.data, widget.spec.path);
    if (existing is List) return existing;
    final list = <dynamic>[];
    writePath(widget.data, widget.spec.path, list);
    return list;
  }

  void _add() {
    final items = _items;
    if (widget.spec.strings) {
      items.add('');
    } else {
      final row = <String, dynamic>{};
      final prefix = widget.spec.idPrefix;
      if (prefix != null) {
        var n = 1;
        while (items.any((e) => e is Map && e['id'] == '$prefix${n.toString().padLeft(3, '0')}')) {
          n++;
        }
        row['id'] = '$prefix${n.toString().padLeft(3, '0')}';
      }
      items.add(row);
    }
    setState(() {});
    widget.changed();
  }

  Widget _input(RepeatField field, JsonMap row) {
    if (field.whenPath != null && readPath(row, field.whenPath!) != field.whenValue) {
      return const SizedBox.shrink();
    }
    if (field.nested != null) {
      return RepeatedFields(spec: field.nested!, data: row, references: widget.references,
        changed: widget.changed);
    }
    final value = readPath(row, field.path)?.toString() ?? '';
    if (field.resource) {
      return ResourcePicker(label: field.label, reference: value,
        onSelected: (v) { writePath(row, field.path, v); widget.changed(); });
    }
    final options = field.codedOptions ??
      (field.reference != null ? {'': 'Seleccionar…', ...?widget.references[field.reference]} :
        field.options != null ? {for (final o in field.options!) o: o.isEmpty ? 'Sin especificar' : o} : null);
    void update(String v) {
      writePath(row, field.path, v);
      setState(() {});
      widget.changed();
    }
    if (options != null) {
      return DropdownButtonFormField<String>(
        key: ValueKey('${field.path}:$value'),
        initialValue: options.containsKey(value) ? value : null,
        isExpanded: true, decoration: InputDecoration(labelText: field.label),
        items: [for (final o in options.entries)
          DropdownMenuItem(value: o.key, child: Text(o.value, overflow: TextOverflow.ellipsis))],
        onChanged: (v) { if (v != null) update(v); },
      );
    }
    return TextFormField(
      key: ValueKey(field.path), initialValue: value, maxLines: field.multiline ? 3 : 1,
      decoration: InputDecoration(labelText: field.label), onChanged: update,
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < items.length; i++)
        Padding(
          key: ValueKey('$_epoch:$i'),
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${widget.spec.title} #${i + 1}')),
              IconButton(tooltip: 'Eliminar', icon: const Icon(Icons.close), onPressed: () {
                items.removeAt(i);
                setState(() => _epoch++);
                widget.changed();
              }),
            ]),
            if (widget.spec.strings)
              TextFormField(
                initialValue: items[i] as String,
                decoration: InputDecoration(labelText: widget.spec.title),
                onChanged: (v) { items[i] = v; widget.changed(); },
              )
            else if (items[i] is JsonMap)
              for (final field in widget.spec.fields) _input(field, items[i] as JsonMap),
          ]),
        ),
      TextButton(onPressed: _add, child: Text(widget.spec.addLabel)),
    ]);
  }
}
