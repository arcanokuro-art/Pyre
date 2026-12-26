// System note — global settings screen (Pyre 1.1.3).
//
// "Add system note" inserts a one-off `/sys` system-role instruction into the
// transcript. It's a power-user feature most people never need, so it's HIDDEN
// from the chat input's ⋮ menu by default; this screen is the single toggle
// that surfaces it. Opened from the Chat Settings hub → "System note". The flag
// lives on `ChatSettings.systemNoteEnabled`, so it persists and rides the
// existing synced-settings unit with the rest of the chat settings.
//
// Styled like the Guide / Live Sheet / Script settings screens (a "How it
// works" explainer + a single toggle Card).

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/how_it_works_card.dart';

class SystemNoteSettingsScreen extends StatelessWidget {
  const SystemNoteSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final enabled = context.watch<AppStore>().chatSettings.systemNoteEnabled;
    return Scaffold(
      appBar: AppBar(title: const Text('Nota del sistema')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // ── How it works ──────────────────────────────────────────────
          const HowItWorksCard(
            title: 'Cómo funciona la nota del sistema',
            subtitle: 'Una instrucción puntual para el modelo durante el chat.',
            sections: [
              HowItWorksSection('Qué es', [
                HowItWorksBlock.paragraph(
                    'Una **nota del sistema** añade una instrucción puntual con el rol del sistema al chat, igual que el comando `/sys`. Úsala para orientar al modelo sin hablar como tu personaje.'),
                HowItWorksBlock.paragraph(
                    'Una nota del sistema, a diferencia de una **guía** temporal, es un mensaje **real**. Permanece en el historial y se envía en cada turno hasta que la elimines. Se parece a una nota **fuera de personaje**, pero usa el rol del sistema.'),
              ]),
              HowItWorksSection('Por qué está desactivada de forma predeterminada', [
                HowItWorksBlock.paragraph(
                    'La acción permanece oculta para mantener limpio el menú hasta que la actives aquí. El comando `/sys` funciona en ambos casos.'),
              ]),
            ],
          ),
          const SizedBox(height: 8),
          // ── Enable toggle ─────────────────────────────────────────────
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: SwitchListTile(
              title: const Text('Mostrar "Añadir nota del sistema"',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                'Añade la acción "Nota del sistema" al menú ⋮ de entrada, junto a Responder por mí y Añadir nota fuera de personaje. El comando /sys siempre funciona.',
                style: TextStyle(color: EmberColors.textMid, fontSize: 12),
              ),
              value: enabled,
              activeThumbColor: EmberColors.primary,
              onChanged: (v) {
                final store = context.read<AppStore>();
                store.updateChatSettings(
                    store.chatSettings.copyWith(systemNoteEnabled: v));
              },
            ),
          ),
        ],
      ),
    );
  }
}
