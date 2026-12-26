import 'package:flutter/material.dart';

import '../../services/attachment_store.dart';
import '../../services/image_pick.dart';
import 'creator_schema.dart';

class ResourcePicker extends StatefulWidget {
  final String label;
  final String? reference;
  final ValueChanged<String> onSelected;
  const ResourcePicker({super.key, required this.label, this.reference, required this.onSelected});

  @override
  State<ResourcePicker> createState() => _ResourcePickerState();
}

class _ResourcePickerState extends State<ResourcePicker> {
  bool _busy = false;
  String? _error;

  Future<void> _pick() async {
    setState(() { _busy = true; _error = null; });
    try {
      final image = await pickOneImage();
      if (image == null || !mounted) return;
      final reference = await externalizeImageBytes(image.bytes);
      if (mounted) widget.onSelected(reference);
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo guardar la imagen.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(widget.label),
    subtitle: Text(_error ?? ((widget.reference ?? '').isEmpty ? 'Sin imagen seleccionada' : 'Imagen seleccionada')),
    trailing: TextButton(onPressed: _busy ? null : _pick, child: const Text('Seleccionar imagen')),
  );
}

class CreatorResources extends StatelessWidget {
  final JsonMap data;
  final VoidCallback changed;
  const CreatorResources({super.key, required this.data, required this.changed});

  @override
  Widget build(BuildContext context) {
    const resources = {
      'avatar': 'Avatar',
      'model_sheet': 'Modelo global / Model Sheet',
      'front_view': 'Vista frontal',
      'back_view': 'Vista trasera',
    };
    return Column(children: [
      for (final entry in resources.entries)
        ResourcePicker(label: entry.value,
          reference: readPath(data, 'visual.resources.${entry.key}') as String?,
          onSelected: (value) {
            writePath(data, 'visual.resources.${entry.key}', value);
            changed();
          }),
    ]);
  }
}
