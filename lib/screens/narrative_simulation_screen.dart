import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/native/pyre_native.dart';
import '../core/native/pyre_simulation.dart';
import '../models/models.dart';
import '../state/app_store.dart';

/// Las variantes seleccionadas distinguen las ramas de una conversación.
/// Los eventos de una rama nunca se escriben en otra.
String narrativeBranchId(List<Message> messages) {
  final choices = [
    for (final message in messages)
      if (message.variants.length > 1)
        [message.id, message.selectedVariant],
  ];
  return choices.isEmpty ? 'principal' : sha256.convert(utf8.encode(jsonEncode(choices))).toString();
}

class NarrativeSimulationScreen extends StatefulWidget {
  final Chat chat;
  const NarrativeSimulationScreen({super.key, required this.chat});

  @override
  State<NarrativeSimulationScreen> createState() => _NarrativeSimulationScreenState();
}

class _NarrativeSimulationScreenState extends State<NarrativeSimulationScreen> {
  final _description = TextEditingController();
  final _trigger = TextEditingController();
  String _mode = 'classic';
  String? _actor;
  String? _path;
  String? _error;
  Map<String, dynamic>? _snapshot;
  Map<String, dynamic>? _proposal;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Map<String, dynamic> _initial(AppStore store) {
    final actors = <String, dynamic>{};
    for (final id in widget.chat.characterIds) {
      final c = store.characterById(id) ?? widget.chat.characterSnapshots[id];
      if (c == null) continue;
      final kind = (c.extensions['pyre_rebuild'] as Map?)?['kind'] ??
          (c.charType == 'female' ? 'char_mujer' : c.charType == 'male' ? 'char_hombre' : null);
      if (kind != 'char_hombre' && kind != 'char_mujer') continue;
      actors[id] = {'kind': kind, 'activity': null, 'known_evidence': <String>[]};
    }
    return {
      'scope': {'story_id': widget.chat.id, 'branch_id': narrativeBranchId(widget.chat.messages)},
      'revision': 0, 'narrative_tick': 0, 'paused': false,
      'actors': actors, 'events': <String, dynamic>{},
    };
  }

  Future<void> _load() async {
    try {
      final store = context.read<AppStore>();
      final initial = _initial(store);
      final path = await PyreNative.databasePath();
      final scope = initial['scope'] as Map<String, dynamic>;
      final saved = await PyreSimulation.load(path, scope['story_id'] as String, scope['branch_id'] as String);
      if (!mounted) return;
      setState(() {
        _path = path;
        _snapshot = saved ?? initial;
        _actor = ((_snapshot!['actors'] as Map).keys.cast<String>()).firstOrNull;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'No se pudo completar la operación de simulación. Revisa los datos e inténtalo de nuevo.');
    }
  }

  Future<void> _preview() async {
    if (_snapshot == null || _actor == null || _description.text.trim().isEmpty) {
      setState(() => _error = 'Selecciona un personaje y escribe el acontecimiento.');
      return;
    }
    if (_mode == 'dynamic' && _trigger.text.trim().isEmpty) {
      setState(() => _error = 'El modo dinámico requiere un desencadenante.');
      return;
    }
    setState(() { _busy = true; _error = null; _proposal = null; });
    try {
      final snapshot = _snapshot!;
      final trigger = _trigger.text.trim();
      final request = <String, dynamic>{
        'scope': snapshot['scope'], 'base_revision': snapshot['revision'],
        'mode': _mode, 'authorized': true, 'trigger': trigger.isEmpty ? null : trigger,
        'through_tick': (snapshot['narrative_tick'] as num).toInt() + 1,
        'max_events': 1,
        'rules': [{
          'id': newId('regla'), 'actor_id': _actor, 'participants': <String>[],
          'first_tick': (snapshot['narrative_tick'] as num).toInt() + 1,
          'interval': null, 'required_evidence': <String>[],
          'trigger': trigger.isEmpty ? null : trigger,
          'description': _description.text.trim(), 'activity': null, 'priority': 0,
        }],
      };
      final proposal = await PyreSimulation.schedule(snapshot, request);
      if (mounted) setState(() {
        _proposal = proposal;
        if ((proposal['events'] as List).isEmpty) _error = 'No hay acontecimientos aplicables.';
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'No se pudo completar la operación de simulación. Revisa los datos e inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    if (_proposal == null || _path == null || _snapshot == null) return;
    setState(() { _busy = true; _error = null; });
    try {
      final snapshot = _snapshot!;
      final scope = snapshot['scope'] as Map<String, dynamic>;
      final current = await PyreSimulation.load(_path!, scope['story_id'] as String, scope['branch_id'] as String);
      if (current == null) await PyreSimulation.create(_path!, snapshot);
      final next = await PyreSimulation.confirm(_path!, _proposal!);
      if (mounted) setState(() { _snapshot = next; _proposal = null; _description.clear(); });
    } catch (e) {
      if (mounted) setState(() => _error = 'No se pudo completar la operación de simulación. Revisa los datos e inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _description.dispose();
    _trigger.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final actors = (snapshot?['actors'] as Map?)?.keys.cast<String>().toList() ?? [];
    final events = (snapshot?['events'] as Map?)?.values.toList() ?? [];
    final store = context.read<AppStore>();
    return Scaffold(
      appBar: AppBar(title: const Text('Simulación narrativa')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('La simulación se ejecuta únicamente cuando solicitas una propuesta.'),
        DropdownButtonFormField<String>(
          initialValue: _mode, decoration: const InputDecoration(labelText: 'Modo'),
          items: const [
            DropdownMenuItem(value: 'classic', child: Text('Clásico')),
            DropdownMenuItem(value: 'dynamic', child: Text('Dinámico')),
            DropdownMenuItem(value: 'autonomous', child: Text('Autónomo')),
          ],
          onChanged: _busy ? null : (v) => setState(() { _mode = v ?? 'classic'; _proposal = null; }),
        ),
        if (_mode != 'classic') ...[
          DropdownButtonFormField<String>(
            key: ValueKey(_actor), initialValue: _actor,
            decoration: const InputDecoration(labelText: 'Personaje'),
            items: [for (final id in actors) DropdownMenuItem(value: id,
              child: Text(store.characterById(id)?.name ?? widget.chat.characterSnapshots[id]?.name ?? id))],
            onChanged: _busy ? null : (v) => setState(() { _actor = v; _proposal = null; }),
          ),
          if (actors.isEmpty) const Text('No hay personajes con un perfil de simulación disponible en este chat.'),
          if (_mode == 'dynamic') TextField(controller: _trigger,
            onChanged: (_) { if (_proposal != null) setState(() => _proposal = null); },
            decoration: const InputDecoration(labelText: 'Desencadenante')),
          TextField(controller: _description, maxLines: 3,
            onChanged: (_) { if (_proposal != null) setState(() => _proposal = null); },
            decoration: const InputDecoration(labelText: 'Acontecimiento propuesto')),
          TextButton(onPressed: _busy ? null : _preview, child: const Text('Preparar propuesta')),
          if (_proposal != null)
            for (final event in _proposal!['events'] as List)
              ListTile(title: Text(event['description'] as String)),
          if ((_proposal?['events'] as List?)?.isNotEmpty == true)
            ElevatedButton(onPressed: _busy ? null : _confirm, child: const Text('Confirmar acontecimiento')),
        ],
        if (_error != null) Text(_error!),
        const Divider(),
        const Text('Acontecimientos confirmados'),
        for (final event in events)
          ListTile(title: Text((event as Map)['description'] as String)),
      ]),
    );
  }
}
