// Wave CY.18.202 — global Live Sheet settings screen.
//
// Single source of truth for the GLOBAL Live Sheet knobs stored on
// `store.liveSheetSettings` (currently the auto-update cadence). Both
// entry points open THIS screen so there is no duplicated editor:
//   • Chat Settings hub  → "Live Sheet"
//   • The per-chat Live Sheet editor's gear icon (live_sheet_screen.dart)
//
// The per-chat enable toggle + entity editing stays on the per-chat
// LiveSheetScreen — this screen only owns the global settings + a short
// "How it works" explainer.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_store.dart';
import '../widgets/how_it_works_card.dart';
import '../widgets/setting_slider.dart';

class LiveSheetSettingsScreen extends StatefulWidget {
  const LiveSheetSettingsScreen({super.key});

  @override
  State<LiveSheetSettingsScreen> createState() =>
      _LiveSheetSettingsScreenState();
}

class _LiveSheetSettingsScreenState extends State<LiveSheetSettingsScreen> {
  late int _autoEvery;
  late bool _newChatsEnabled;

  @override
  void initState() {
    super.initState();
    final ls = context.read<AppStore>().liveSheetSettings;
    _autoEvery = ls.autoEvery;
    _newChatsEnabled = ls.newChatsEnabled;
  }

  void _commit() {
    final store = context.read<AppStore>();
    // H-4: mutating store.liveSheetSettings.* in place then calling a bare
    // notifyAndPersist() never bumps settingsMtime, so this global settings
    // unit saved locally but never propagated to a paired device. Route
    // through the updateLiveSheetSettings funnel (app_store.dart), which
    // stamps settingsMtime via _touchSettings.
    final ls = store.liveSheetSettings;
    ls.autoEvery = _autoEvery;
    ls.newChatsEnabled = _newChatsEnabled;
    store.updateLiveSheetSettings(ls);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ficha dinámica')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // ── How it works ──────────────────────────────────────────────
          // Wave CY.18.206: rich, structured explainer (shared renderer /
          // styling, collapsed by default). Copy kept accurate to
          // live_sheet.dart + the LiveSheet model (5 sections: appearance,
          // clothing, conditions, possessions, facts; locked facts; per-
          // entity seed; authoritative re-injection every turn).
          const HowItWorksCard(
            title: 'Cómo funciona la ficha dinámica',
            subtitle: 'Qué es, cómo registra el estado y cómo controlarla.',
            sections: [
              HowItWorksSection('Qué es', [
                HowItWorksBlock.paragraph(
                    'La **ficha dinámica** registra el estado actual de cada personaje en el chat, como su apariencia y vestimenta.'),
                HowItWorksBlock.paragraph(
                    'Se incorpora al contexto en cada turno para recordar los detalles que cambian con el tiempo.'),
              ]),
              HowItWorksSection('Cómo funciona', [
                HowItWorksBlock.bullet(
                    '**Actívala por chat** desde el menú del chat → Ficha dinámica y elige a quién seguir.'),
                HowItWorksBlock.bullet(
                    '**La IA actualiza la ficha** cada N turnos del personaje usando la conversación reciente.'),
                HowItWorksBlock.bullet(
                    '**Puedes editar los datos** en cualquier momento.'),
                HowItWorksBlock.bullet(
                    '**Los datos bloqueados** nunca se sobrescriben. Bloquea los detalles que deben permanecer fijos.'),
                HowItWorksBlock.bullet(
                    'La ficha actual se incorpora al contexto para que el modelo conozca el último estado.'),
              ]),
              HowItWorksSection('Ajustes', [
                HowItWorksBlock.bullet(
                    '**Actualizar cada N turnos** · frecuencia de actualización. Usa 0 para actualizar solo manualmente.'),
              ]),
              HowItWorksSection('Controles por chat', [
                HowItWorksBlock.bullet(
                    '**Añadir, editar o quitar** entidades y sus datos.'),
                HowItWorksBlock.bullet(
                    '**Bloquear un dato** para impedir que la IA lo cambie.'),
                HowItWorksBlock.bullet(
                    '**Obtener del chat** · deja que la IA complete el estado actual a partir de la conversación.'),
                HowItWorksBlock.bullet(
                    '**Actualizar ahora** · fuerza una actualización inmediata.'),
              ]),
              HowItWorksSection('Cuándo usarlo', [
                HowItWorksBlock.paragraph(
                    'En historias largas donde cambian el aspecto, la ropa o las condiciones de los personajes.'),
              ]),
              HowItWorksSection('Nota', [
                HowItWorksBlock.paragraph(
                    'La ficha registra cambios importantes y duraderos. Escribe y bloquea manualmente los detalles imprescindibles.'),
              ]),
            ],
          ),
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: SwitchListTile(
              value: _newChatsEnabled,
              onChanged: (v) {
                setState(() => _newChatsEnabled = v);
                _commit();
              },
              title: const Text('Los chats nuevos empiezan con la ficha dinámica activada'),
              subtitle: const Text(
                  'Si se desactiva, los chats nuevos no registrarán el estado automáticamente.'
                  'desactivado. Los chats existentes y su ajuste individual '
                  'no cambian. «Actualizar estado ahora» siempre funciona.'),
            ),
          ),
          // ── Auto-update cadence ───────────────────────────────────────
          SliderCard(
            label: 'Actualizar automáticamente cada',
            subtitle: _autoEvery <= 0
                ? 'Actualización automática desactivada. Usa «Actualizar estado ahora» manualmente.'
                : 'Pyre actualiza la ficha cada $_autoEvery turnos de personaje. '
                    '0 desactiva la actualización automática.',
            value: _autoEvery.toDouble(),
            min: 0,
            max: 30,
            divisions: 30,
            display: _autoEvery <= 0 ? 'desactivado' : '$_autoEvery turnos',
            onChanged: (v) {
              setState(() => _autoEvery = v.round());
            },
            onChangeEnd: (_) => _commit(),
          ),
        ],
      ),
    );
  }
}
