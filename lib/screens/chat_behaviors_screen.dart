// Wave CY.18.202 — "Behaviors" sub-screen.
//
// Holds the generation / interaction BEHAVIOUR options lifted out of
// the old flat Chat Settings screen:
//   • Delete behavior        (what deleting a message does)
//   • Ask persona on new chat
//
// Delete behavior + Ask persona bind to `ChatSettings` (persist via
// updateChatSettings). Audit B4(b) (owner-decided): the "Streaming" toggle
// that used to live here (bound to the global `ModelSettings.stream`) was
// removed — no send path ever consulted that field, so flipping it did
// nothing observable. `ModelSettings.stream` itself stays parsed (backup/
// sync compat); it's just no longer surfaced in the UI.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/how_it_works_card.dart';

class ChatBehaviorsScreen extends StatefulWidget {
  const ChatBehaviorsScreen({super.key});

  @override
  State<ChatBehaviorsScreen> createState() => _ChatBehaviorsScreenState();
}

class _ChatBehaviorsScreenState extends State<ChatBehaviorsScreen> {
  late ChatSettings _draft;

  @override
  void initState() {
    super.initState();
    // Audit presets-regex-appearance-01: carry ALL 15 ChatSettings fields into
    // the draft via copyWith(). This screen only edits deleteBehavior +
    // askPersonaOnNewChat, but `updateChatSettings` does a FULL replace — so a
    // partial draft (the old code copied only 7 fields) silently reset every
    // bubble/background customization to its constructor default on commit.
    // Cloning the live settings preserves the 8 appearance fields this screen
    // doesn't manage.
    _draft = context.read<AppStore>().chatSettings.copyWith();
  }

  void _commit() => context.read<AppStore>().updateChatSettings(_draft);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Comportamiento')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // ── How it works ──────────────────────────────────────────────
          const HowItWorksCard(
            title: 'Cómo funciona el comportamiento',
            subtitle: 'Qué controla cada opción.',
            sections: [
              HowItWorksSection('Qué es', [
                HowItWorksBlock.paragraph(
                    'Estos ajustes controlan qué ocurre al eliminar mensajes y cómo se inicia un chat nuevo.'),
                HowItWorksBlock.paragraph(
                    'Son ajustes **globales** y se aplican a todos los chats.'),
              ]),
              HowItWorksSection('Opciones', [
                HowItWorksBlock.bullet(
                    '**Eliminación** · elige si se elimina un mensaje o también los posteriores.'),
                HowItWorksBlock.bullet(
                    '**Preguntar perfil en chat nuevo** · al activar esta opción se abre el selector de perfil. Al desactivarla se usa el predeterminado.'),
                // Audit B4(b): the Streaming bullet left with its toggle —
                // replies always stream; describing a removed switch here
                // would be stale help text.
              ]),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Comportamiento al eliminar',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    'Al eliminar un mensaje del chat.',
                    style:
                        TextStyle(color: EmberColors.textMid, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<DeleteBehavior>(
                    segments: const [
                      ButtonSegment(
                        value: DeleteBehavior.onlyThis,
                        label: Text('Solo este mensaje'),
                      ),
                      ButtonSegment(
                        value: DeleteBehavior.thisAndAfter,
                        label: Text('Este mensaje y posteriores'),
                      ),
                    ],
                    selected: {_draft.deleteBehavior},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) {
                      setState(() => _draft.deleteBehavior = s.first);
                      _commit();
                    },
                    style: ButtonStyle(
                      backgroundColor:
                          WidgetStateProperty.resolveWith((states) {
                        return states.contains(WidgetState.selected)
                            ? EmberColors.primary
                            : EmberColors.bgElevated;
                      }),
                      foregroundColor:
                          WidgetStateProperty.resolveWith((states) {
                        return states.contains(WidgetState.selected)
                            ? Colors.white
                            : EmberColors.textMid;
                      }),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Wave CY.15: persona-on-new-chat behaviour
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: SwitchListTile(
              title: const Text('Preguntar perfil en chat nuevo',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                'Al activarlo, un chat nuevo muestra primero el selector de perfil. Al desactivarlo, usa el perfil predeterminado.',
                style:
                    TextStyle(color: EmberColors.textMid, fontSize: 12),
              ),
              value: _draft.askPersonaOnNewChat,
              activeThumbColor: EmberColors.primary,
              onChanged: (v) {
                setState(() => _draft.askPersonaOnNewChat = v);
                _commit();
              },
            ),
          ),
          // Audit B4(b): the "Streaming" toggle (bound to the global
          // `ModelSettings.stream`) was removed 1.2.1 — no send path ever
          // consulted that field, so flipping it did nothing observable.
          // `ModelSettings.stream` itself stays (backup/sync compat).
        ],
      ),
    );
  }
}
