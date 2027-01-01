// Wave CY.18.202 — global Script settings screen.
//
// Single source of truth for the GLOBAL Script knobs stored on
// `store.scriptSettings` (currently the active-beats injection cap).
// Both entry points open THIS screen so there is no duplicated editor:
//   • Chat Settings hub  → "Script"
//   • The per-chat Script editor's gear icon (script_screen.dart)
//
// The per-chat beat list (plant / edit / mark done) stays on the
// per-chat ScriptScreen — this screen only owns the global settings +
// a short "How it works" explainer.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_store.dart';
import '../widgets/how_it_works_card.dart';
import '../widgets/setting_slider.dart';

class ScriptSettingsScreen extends StatefulWidget {
  const ScriptSettingsScreen({super.key});

  @override
  State<ScriptSettingsScreen> createState() => _ScriptSettingsScreenState();
}

class _ScriptSettingsScreenState extends State<ScriptSettingsScreen> {
  late int _beatsCap;

  @override
  void initState() {
    super.initState();
    _beatsCap = context.read<AppStore>().scriptSettings.beatsCap;
  }

  void _commit() {
    final store = context.read<AppStore>();
    // H-4: mutating store.scriptSettings.* in place then calling a bare
    // notifyAndPersist() never bumps settingsMtime, so this global settings
    // unit saved locally but never propagated to a paired device. Route
    // through the updateScriptSettings funnel (app_store.dart), which stamps
    // settingsMtime via _touchSettings.
    final ss = store.scriptSettings;
    ss.beatsCap = _beatsCap;
    store.updateScriptSettings(ss);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Guion')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // ── How it works ──────────────────────────────────────────────
          // Wave CY.18.206: rich, structured explainer (shared renderer /
          // styling, collapsed by default). Copy kept accurate to
          // story_roadmap.dart — beats are injected as SOFT direction with
          // anti-rush framing; "done" beats drop out of injection.
          const HowItWorksCard(
            title: 'Cómo funciona el guion',
            subtitle: 'Qué es, cómo regula el ritmo y cómo controlarlo.',
            sections: [
              HowItWorksSection('Qué es', [
                HowItWorksBlock.paragraph(
                    'El **guion** permite proponer hitos futuros. Pyre orienta la historia hacia ellos de manera gradual.'),
                HowItWorksBlock.paragraph(
                    'Define el destino y la IA avanza hacia él con el tiempo.'),
              ]),
              HowItWorksSection('Cómo funciona', [
                HowItWorksBlock.bullet(
                    '**Añade hitos** desde el menú del chat → Guion. Escribe una idea breve y concreta para cada uno.'),
                HowItWorksBlock.bullet(
                    'Los hitos activos sirven como orientación suave. El modelo los anticipa poco a poco conforme avanza la historia.'),
                HowItWorksBlock.bullet(
                    '**Marca un hito como completado** cuando ocurra. El editor también puede apartar hitos cumplidos.'),
              ]),
              HowItWorksSection('Ajustes', [
                HowItWorksBlock.bullet(
                    '**Insertar como máximo N indicaciones** · limita los hitos activos enviados al modelo. Usa 0 para enviarlos todos.'),
              ]),
              HowItWorksSection('Controles por chat', [
                HowItWorksBlock.bullet(
                    '**Añadir** un hito nuevo.'),
                HowItWorksBlock.bullet(
                    '**Editar** el texto de un hito.'),
                HowItWorksBlock.bullet(
                    '**Marcar como completado** cuando se cumpla.'),
                HowItWorksBlock.bullet(
                    '**Reactivar** un hito completado para volver a usarlo.'),
              ]),
              HowItWorksSection('Cuándo usarlo', [
                HowItWorksBlock.paragraph(
                    'Cuando tengas un giro o destino en mente y quieras que la historia llegue a él de forma natural.'),
              ]),
              HowItWorksSection('Nota', [
                HowItWorksBlock.paragraph(
                    'Los hitos son una orientación flexible. El modelo ajusta el ritmo y el momento exacto puede variar. Las ideas breves suelen funcionar mejor.'),
              ]),
            ],
          ),
          // ── Beats cap ─────────────────────────────────────────────────
          SliderCard(
            label: 'Insertar como máximo N indicaciones',
            subtitle: _beatsCap <= 0
                ? 'Todas las indicaciones activas se envían al modelo en cada turno.'
                : 'Solo se envía el número indicado de instrucciones activas ($_beatsCap) '
                    'se envían en cada turno. Es útil si tienes muchas pendientes '
                    'para reducir el tamaño del contexto. '
                    'Con 0 se envían todas las indicaciones.',
            value: _beatsCap.toDouble(),
            min: 0,
            max: 20,
            divisions: 20,
            display: _beatsCap <= 0 ? 'todas' : '$_beatsCap',
            onChanged: (v) {
              setState(() => _beatsCap = v.round());
            },
            onChangeEnd: (_) => _commit(),
          ),
        ],
      ),
    );
  }
}
