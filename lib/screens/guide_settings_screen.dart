// Guide (guided generations) — global settings screen.
//
// Single source of truth for the GLOBAL Guide knobs stored on
// `store.guideSettings`. Opened from the Chat Settings hub → "Guide".
//
// A "guide" is a TRANSIENT, one-shot instruction injected for a single
// generation and then discarded — it is never saved to chat history and
// never syncs. The in-chat affordances (Guide the reply / Regenerate with a
// guide / Guide my message) arrive in a follow-up update; this screen owns
// the global settings + a "How it works" explainer styled like the LTM /
// Live Sheet / Script screens.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/how_it_works_card.dart';

class GuideSettingsScreen extends StatefulWidget {
  const GuideSettingsScreen({super.key});

  @override
  State<GuideSettingsScreen> createState() => _GuideSettingsScreenState();
}

class _GuideSettingsScreenState extends State<GuideSettingsScreen> {
  late GuideSettings _draft;

  @override
  void initState() {
    super.initState();
    final src = context.read<AppStore>().guideSettings;
    _draft = GuideSettings(
      enabled: src.enabled,
      injectionPosition: src.injectionPosition,
      defaultPerspective: src.defaultPerspective,
      mtime: src.mtime,
    );
  }

  void _commit() => context.read<AppStore>().updateGuideSettings(_draft);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Guía')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // ── How it works ──────────────────────────────────────────────
          const HowItWorksCard(
            title: 'Cómo funciona la guía',
            subtitle: 'Orienta una respuesta o redacta tu propio mensaje.',
            sections: [
              HowItWorksSection('Qué es', [
                HowItWorksBlock.paragraph(
                    'La **guía** orienta una sola respuesta mediante una instrucción puntual que no se guarda en el chat.'),
                HowItWorksBlock.paragraph(
                    'Una nota fuera de personaje se guarda en el historial y el guion conserva sus hitos. La guía se descarta tras su uso.'),
              ]),
              HowItWorksSection('Las tres acciones', [
                HowItWorksBlock.bullet(
                    '**Guiar la respuesta** · escribe una instrucción breve sobre el tono, los acontecimientos o los detalles del siguiente mensaje.'),
                HowItWorksBlock.bullet(
                    '**Regenerar con una guía** · crea una variante de la respuesta actual con una indicación.'),
                HowItWorksBlock.bullet(
                    '**Guiar mi mensaje** · escribe un esquema para que Pyre redacte un mensaje con la voz de tu perfil.'),
              ]),
              HowItWorksSection('Ajustes', [
                HowItWorksBlock.bullet(
                    '**Activar guía** · muestra u oculta las acciones de guía en los menús del chat.'),
                HowItWorksBlock.bullet(
                    '**Ubicación de la guía** · coloca la nota al final de las instrucciones o antes de tu último mensaje.'),
                HowItWorksBlock.bullet(
                    '**Perspectiva predeterminada** · primera, segunda o tercera persona para redactar tu mensaje.'),
              ]),
              HowItWorksSection('Nota', [
                HowItWorksBlock.paragraph(
                    'La guía orienta la siguiente generación. El modelo escribe la respuesta y su efecto no se conserva en turnos posteriores.'),
              ]),
              HowItWorksSection('Dónde encontrarla', [
                HowItWorksBlock.paragraph(
                    'Con la guía activada, mantén pulsada una respuesta para orientarla o regenerarla. Usa la barra de entrada para guiar tu mensaje.'),
              ]),
            ],
          ),
          const SizedBox(height: 8),
          // ── Enable toggle ─────────────────────────────────────────────
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: SwitchListTile(
              title: const Text('Activar guía',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                'Muestra las acciones de guía en el chat. Las guías nunca se guardan en el historial.',
                style: TextStyle(color: EmberColors.textMid, fontSize: 12),
              ),
              value: _draft.enabled,
              activeThumbColor: EmberColors.primary,
              onChanged: (v) {
                setState(() => _draft.enabled = v);
                _commit();
              },
            ),
          ),
          // ── Injection position ────────────────────────────────────────
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Ubicación de la guía',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    'Dónde se coloca la instrucción puntual en el mensaje al modelo.',
                    style:
                        TextStyle(color: EmberColors.textMid, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<GuideInjectionPosition>(
                    segments: const [
                      ButtonSegment(
                        value: GuideInjectionPosition.systemNoteAtEnd,
                        label: Text('Nota del sistema al final'),
                      ),
                      ButtonSegment(
                        value: GuideInjectionPosition.beforeLastUserTurn,
                        label: Text('Antes de mi último mensaje'),
                      ),
                    ],
                    selected: {_draft.injectionPosition},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) {
                      setState(() => _draft.injectionPosition = s.first);
                      _commit();
                    },
                    style: _segStyle(),
                  ),
                ],
              ),
            ),
          ),
          // ── Default perspective ───────────────────────────────────────
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Perspectiva predeterminada',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    'Punto de vista de "Guiar mi mensaje". Puedes cambiarlo para cada mensaje.',
                    style:
                        TextStyle(color: EmberColors.textMid, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<GuidePerspective>(
                    segments: const [
                      ButtonSegment(
                        value: GuidePerspective.first,
                        label: Text('Primera'),
                      ),
                      ButtonSegment(
                        value: GuidePerspective.second,
                        label: Text('Segunda'),
                      ),
                      ButtonSegment(
                        value: GuidePerspective.third,
                        label: Text('Tercera'),
                      ),
                    ],
                    selected: {_draft.defaultPerspective},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) {
                      setState(() => _draft.defaultPerspective = s.first);
                      _commit();
                    },
                    style: _segStyle(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Shared segmented-button styling (mirrors ChatBehaviorsScreen).
  ButtonStyle _segStyle() => ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? EmberColors.primary
              : EmberColors.bgElevated;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? Colors.white
              : EmberColors.textMid;
        }),
      );
}
