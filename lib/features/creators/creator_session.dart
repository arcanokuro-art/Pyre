import 'package:flutter/material.dart';

import '../../core/native/pyre_native.dart';
import '../../services/ui_error_es_mx.dart';
import 'creator_form.dart';
import 'creator_resources.dart';
import 'creator_schema.dart';

/// Documento de trabajo. Los metadatos de recursos se separan de los campos
/// editables para conservar también claves desconocidas al volver a guardar.
class CreatorDocument {
  final String id;
  final CreatorKind kind;
  final int revision;
  final JsonMap fields;
  final JsonMap metadata;

  const CreatorDocument({required this.id, required this.kind,
    required this.revision, required this.fields, required this.metadata});

  factory CreatorDocument.fromProfile(JsonMap profile) {
    final kind = CreatorKind.values.firstWhere((k) => k.key == profile['kind']);
    final fields = Map<String, dynamic>.from(profile['fields'] as Map);
    final metadata = Map<String, dynamic>.from(
      (fields.remove('__pyre_recursos') as Map?) ?? const {},
    );
    return CreatorDocument(id: profile['id'] as String, kind: kind,
      revision: (profile['revision'] as num).toInt(), fields: fields, metadata: metadata);
  }

  JsonMap nextProfile(JsonMap updatedFields, JsonMap updatedMetadata) => {
    'id': id, 'kind': kind.key, 'revision': revision + 1,
    'fields': {...updatedFields, '__pyre_recursos': updatedMetadata},
  };
}

typedef SaveCreatorProfile = Future<JsonMap> Function(JsonMap profile, int expectedRevision);

/// Sesión de edición nativa. La pantalla que la abre decide cómo presentar el
/// perfil guardado. La escritura se confirma antes de devolver el resultado.
class CreatorSession extends StatefulWidget {
  final CreatorDocument document;
  final Map<String, Map<String, String>> references;
  final Map<String, String> lorebooks;
  final SaveCreatorProfile? save;
  final ValueChanged<JsonMap>? onSaved;
  final CreatorSchema? schema;

  const CreatorSession({super.key, required this.document,
    this.references = const {}, this.lorebooks = const {}, this.save, this.schema, this.onSaved});

  @override
  State<CreatorSession> createState() => _CreatorSessionState();
}

class _CreatorSessionState extends State<CreatorSession> {
  late JsonMap _fields = Map<String, dynamic>.from(widget.document.fields);
  late JsonMap _metadata = Map<String, dynamic>.from(widget.document.metadata);
  final _formKey = GlobalKey<CreatorFormState>();
  bool _saving = false;
  String? _error;

  bool get _user => widget.document.kind == CreatorKind.userHombre ||
      widget.document.kind == CreatorKind.userMujer;

  List<String> _ids(String key) => List<String>.from(_metadata[key] as List? ?? const []);
  void _set(String key, dynamic value) => setState(() => _metadata[key] = value);

  Future<void> _save() async {
    final form = _formKey.currentState;
    final validation = form?.validateFields() ?? (form == null ? 'Espera a que cargue el creador.' : null);
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    final fields = form!.snapshot();
    setState(() { _saving = true; _error = null; });
    try {
      final profile = widget.document.nextProfile(fields, _metadata);
      final result = await (widget.save ?? PyreNative.saveProfile)(profile, widget.document.revision);
      if (mounted) {
        widget.onSaved?.call(result);
        Navigator.of(context).pop(result);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error is PyreNativeError ? error.message : detalleErrorEsMx(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _lorebooks() {
    final ids = _ids('lorebooks');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final id in ids)
        ListTile(title: Text(widget.lorebooks[id] ?? id),
          trailing: IconButton(tooltip: 'Quitar', icon: const Icon(Icons.close),
            onPressed: () => _set('lorebooks', ids.where((x) => x != id).toList()))),
      TextButton(onPressed: () async {
        final choice = await showDialog<String>(context: context, builder: (context) => AlertDialog(
          title: const Text('Vincular libro de conocimientos'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (widget.lorebooks.isEmpty) const Text('No hay libros de conocimientos disponibles.'),
            for (final book in widget.lorebooks.entries)
              if (!ids.contains(book.key))
                ListTile(title: Text(book.value), onTap: () => Navigator.pop(context, book.key)),
          ])),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar'))],
        ));
        if (choice != null && mounted) _set('lorebooks', [...ids, choice]);
      }, child: const Text('Vincular libro de conocimientos')),
    ]);
  }

  Widget _media() {
    final gallery = _ids('galeria');
    return Column(children: [
      ResourcePicker(label: 'Avatar', reference: _metadata['avatar'] as String?,
        onSelected: (value) => _set('avatar', value)),
      const Align(alignment: Alignment.centerLeft, child: Text('Galería')),
      for (var i = 0; i < gallery.length; i++)
        ListTile(title: Text('Imagen ${i + 1}'),
          leading: CreatorImagePreview(reference: gallery[i]),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (i > 0) IconButton(tooltip: 'Mover antes', icon: const Icon(Icons.arrow_upward),
              onPressed: () {
                final next = [...gallery];
                final item = next.removeAt(i);
                next.insert(i - 1, item);
                _set('galeria', next);
              }),
            IconButton(tooltip: 'Usar como avatar', icon: const Icon(Icons.person_outline),
              onPressed: () => _set('avatar', gallery[i])),
            IconButton(tooltip: 'Quitar', icon: const Icon(Icons.close), onPressed: () {
              final next = [...gallery]..removeAt(i);
              _set('galeria', next);
            }),
          ])),
      ResourcePicker(label: 'Añadir imagen a galería', onSelected: (value) => _set('galeria', [...gallery, value])),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Crear perfil'),
      actions: [TextButton(onPressed: _saving ? null : _save, child: const Text('Guardar'))]),
    body: Column(children: [
      if (_error != null) Padding(padding: const EdgeInsets.all(8), child: Text(_error!)),
      Expanded(child: CreatorForm(key: _formKey, kind: widget.document.kind, initial: _fields, schema: widget.schema,
        references: widget.references, onChanged: (value) => _fields = value,
        header: ExpansionTile(title: const Text('Avatar y galería'), children: [_media()]),
        footer: _user ? Column(children: [
          ExpansionTile(title: const Text('Libros de conocimientos'), children: [_lorebooks()]),
          CheckboxListTile(title: const Text('Persona predeterminada'),
            value: _metadata['predeterminada'] == true,
            onChanged: (value) => _set('predeterminada', value ?? false)),
        ]) : null,
        sectionContent: (section, data, changed) {
          if (!_user && section == 'lorebooks') return _lorebooks();
          return const SizedBox.shrink();
        },
      )),
    ]),
  );
}
