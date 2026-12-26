// Global long-term memory preferences.
//
// Wave CY.18: memory is no longer a single overwriteable summary —
// each chat keeps a CHAIN of branch-aware [MemoryCheckpoint]s
// (see lib/services/memory.dart). The settings here drive every
// chat's auto-summariser:
//   - Auto-checkpoint frequency (autoEvery)
//       N messages between checkpoints. 0 disables the auto-trigger
//       across all chats — manual "Summarise now" still works.
//   - Target words per checkpoint (memoryLimit)
//       Interpolated into the {{words}} placeholder in the summary
//       prompt. Acts as a soft cap on each checkpoint's length so
//       the chain stays bounded as the chat grows.
//   - Summary Prompt (summaryPrompt)
//       The system prompt the summariser uses. Supports {{words}}.
//
// The per-chat Memory screen (screens/memory_screen.dart) shows the
// actual checkpoint chain and lets the user retry / delete entries
// or toggle memory off for that single chat.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/how_it_works_card.dart';

class LongTermMemoryScreen extends StatefulWidget {
  const LongTermMemoryScreen({super.key});

  @override
  State<LongTermMemoryScreen> createState() => _LongTermMemoryScreenState();
}

class _LongTermMemoryScreenState extends State<LongTermMemoryScreen> {
  late MemorySettings _draft;
  late TextEditingController _promptCtl;

  @override
  void initState() {
    super.initState();
    final store = context.read<AppStore>();
    final src = store.memorySettings;
    _draft = MemorySettings(
      autoEvery: src.autoEvery,
      memoryLimit: src.memoryLimit,
      summaryPrompt: src.summaryPrompt,
      newChatsEnabled: src.newChatsEnabled,
    );
    _promptCtl = TextEditingController(text: src.summaryPrompt);
  }

  @override
  void dispose() {
    _promptCtl.dispose();
    super.dispose();
  }

  void _commit() {
    _draft.summaryPrompt = _promptCtl.text;
    context.read<AppStore>().updateMemorySettings(_draft);
  }

  void _restore() {
    setState(() {
      _draft = MemorySettings();
      _promptCtl.text = _draft.summaryPrompt;
    });
    _commit();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Puntos de control'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: OutlinedButton(
              onPressed: _restore,
              child: const Text('Restaurar'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // Wave CY.18.206: rich, structured "How it works" explainer —
          // same shared renderer / styling as the Character Creator card.
          // Collapsed by default. Copy is kept accurate to memory.dart
          // (branch-aware checkpoint chain, story-style recap, auto-
          // continue on truncation, near-top injection).
          const HowItWorksCard(
            title: 'Cómo funcionan los puntos de control',
            subtitle: 'Qué son, cómo se crean los resúmenes y cómo controlarlos.',
            sections: [
              HowItWorksSection('Qué es', [
                HowItWorksBlock.paragraph(
                    'Un juego de rol puede superar la ventana de contexto del modelo. Los puntos de control resumen la conversación anterior para conservar la continuidad.'),
                HowItWorksBlock.paragraph(
                    'El modelo recuerda quién hizo qué y el estado de la historia usando una fracción de los tokens.'),
              ]),
              HowItWorksSection('Cómo se crea el resumen', [
                HowItWorksBlock.paragraph(
                    'Cada N mensajes se escribe un nuevo **punto de control**. Cada uno añade un párrafo al resumen en curso.'),
                HowItWorksBlock.bullet(
                    'Cada rama conserva sus propios puntos de control válidos. Al regenerar o crear una rama se respeta su historial.'),
                HowItWorksBlock.bullet(
                    'El resumen se inserta cerca del inicio de las instrucciones para que el modelo lo use como antecedente.'),
                HowItWorksBlock.bullet(
                    'Si un resumen termina a mitad de frase, Pyre intenta completarlo automáticamente.'),
              ]),
              HowItWorksSection('Ajustes', [
                HowItWorksBlock.bullet(
                    '**Frecuencia automática** · número de mensajes nuevos antes del siguiente punto de control.'),
                HowItWorksBlock.bullet(
                    '**Palabras por punto de control** · límite aproximado de extensión.'),
                HowItWorksBlock.bullet(
                    '**Instrucción de resumen** · admite el marcador {{words}}.'),
              ]),
              HowItWorksSection('Controles por chat', [
                HowItWorksBlock.paragraph(
                    'Abre el menú del chat → Puntos de control para administrar su resumen.'),
                HowItWorksBlock.bullet(
                    '**Editar** · corrige el resumen que verán los próximos turnos.'),
                HowItWorksBlock.bullet(
                    '**Reintentar** · regenera solo ese fragmento de la conversación.'),
                HowItWorksBlock.bullet(
                    '**Resumir ahora** · crea un punto de control sin esperar.'),
                HowItWorksBlock.bullet(
                    '**Activar puntos de control** · al desactivarlos no se crea ni se inserta el resumen automático.'),
              ]),
              HowItWorksSection('Notas', [
                HowItWorksBlock.bullet(
                    'Un resumen de IA puede perder matices. Puedes editarlo para recuperar detalles importantes.'),
                HowItWorksBlock.bullet(
                    'Un modelo adecuado mejora los resúmenes. Si el razonamiento se mezcla con el texto o el resumen se corta, revisa el modelo.'),
              ]),
            ],
          ),
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: SwitchListTile(
              value: _draft.newChatsEnabled,
              onChanged: (v) {
                setState(() => _draft.newChatsEnabled = v);
                _commit();
              },
              title: const Text('Los chats nuevos empiezan con puntos de control activados'),
              subtitle: const Text(
                  'Al desactivarlo, los chats nuevos no generan puntos de control automáticamente. Los chats existentes no cambian y aún puedes resumir manualmente.'),
            ),
          ),
          _SliderCard(
            label: 'Frecuencia automática',
            // 2026-07-04 (Gui: "não dispara quando devia"): honest unit — the
            // counter counts CHARACTER replies, not every message (a run of
            // your own messages/OOC never trips it).
            subtitle:
                'Crea un punto de control cada N respuestas del personaje. Tus mensajes no cuentan. Usa 0 para desactivar el resumen automático.',
            value: _draft.autoEvery.toDouble(),
            min: 0,
            max: 60,
            divisions: 60,
            display: _draft.autoEvery.toString(),
            onChanged: (v) => setState(() => _draft.autoEvery = v.round()),
            onChangeEnd: (_) => _commit(),
          ),
          _SliderCard(
            label: 'Palabras objetivo por punto de control',
            subtitle:
                'Límite aproximado de extensión de cada punto de control. Se inserta en el marcador {{words}}.',
            value: _draft.memoryLimit.toDouble(),
            min: 100,
            max: 5000,
            divisions: 49,
            display: _draft.memoryLimit.toString(),
            onChanged: (v) =>
                setState(() => _draft.memoryLimit = v.round()),
            onChangeEnd: (_) => _commit(),
          ),
          // Wave CY.18.202: the Live Sheet cadence slider that lived here
          // (Wave 174) moved to its own screen — Chat Settings → Live
          // Sheet — so the global Live Sheet knob has a single home.
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Instrucción de resumen',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Instrucción del sistema enviada al modelo para crear el resumen. Admite {{words}}.',
                    style: TextStyle(
                        color: EmberColors.textMid, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _promptCtl,
                    maxLines: 8,
                    minLines: 4,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => _commit(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SliderCard extends StatelessWidget {
  final String label;
  final String subtitle;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String display;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  const _SliderCard({
    required this.label,
    required this.subtitle,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.display,
    required this.onChanged,
    this.onChangeEnd,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                            color: EmberColors.textMid, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  display,
                  style: TextStyle(
                    color: EmberColors.textMid,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape:
                    const RoundSliderThumbShape(enabledThumbRadius: 8),
              ),
              child: Slider(
                // Bug 4 fix: clamp to [min,max] before handing to Material
                // Slider — a synced/hand-edited value outside range trips
                // Slider's assert (debug crash) or mis-renders (release).
                // We clamp the DISPLAYED value only; the stored setting is
                // intentionally left unchanged so the user can see it in
                // the label and decide whether to keep or adjust it.
                value: value.clamp(min, max),
                min: min,
                max: max,
                divisions: divisions,
                activeColor: EmberColors.primary,
                onChanged: onChanged,
                onChangeEnd: onChangeEnd,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
