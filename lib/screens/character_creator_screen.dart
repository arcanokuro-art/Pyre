// Wave CY.18.32: unified Character Creator settings screen.
//
// This screen consolidates what used to be two separate More entries:
//   - "Character Creator prompt" (Wave CY.18.10 — your additions
//     textarea + read-only base prompts)
//   - "Character Creator help" (Wave G — how the creator works,
//     model recommendations)
//
// And ALSO pulls in:
//   - "About Me" (Wave CY.18.30 — was on the Profile screen, but
//     conceptually belongs here next to "Your additions" since both
//     feed the architect's system prompt). Profile keeps the avatar
//     + username; this screen owns the creator-context fields.
//
// Layout, top to bottom:
//   1. Recommended models banner (DeepSeek V4 Pro for the creator;
//      Qwen 3.6 Plus Uncensored for vision) — front and centre so
//      users don't burn hours on a bad model before realising why
//      the experience is awful.
//   2. Your additions card — custom architect rules, debounce-saved.
//   3. Architect prompt preset — the active forkable CreatorPreset
//      with a button to manage/fork it (opens CreatorPresetsScreen).
//   4. How it works — collapsible help with the rest of the content
//      from the old standalone help screen (phases, attach buttons,
//      tips, troubleshooting).
//
// Wave CY.18.108: the old read-only base-prompt viewers (sections that
// just displayed kCardAssistantPrompt etc. behind ExpansionTiles) were
// removed. The forkable CreatorPreset (Wave 107) — previously its own
// "Creator Prompts" More entry — replaces them: the user sees the
// active preset and forks/edits it here instead of merely reading the
// shipped prompts. The runtime already swaps the base architect prompt
// from the active preset (`_architectPromptForSession`), so this is a
// pure UI/navigation consolidation.
//
// The screen is one ListView so everything scrolls naturally. No tabs
// (over-engineering for ~4 sections), no separate sub-screens beyond
// the preset manager (which is shared with nothing else now).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/creator_schema.dart' show CreatorDescriptionSize;
import '../services/token_estimate.dart';
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/how_it_works_card.dart';
import '../widgets/setting_slider.dart';
import 'creator_presets_screen.dart';

class CharacterCreatorScreen extends StatefulWidget {
  const CharacterCreatorScreen({super.key});

  @override
  State<CharacterCreatorScreen> createState() =>
      _CharacterCreatorScreenState();
}

class _CharacterCreatorScreenState extends State<CharacterCreatorScreen> {
  late final TextEditingController _additionsCtl;
  late final AppStore _store;
  Timer? _additionsDebounce;

  @override
  void initState() {
    super.initState();
    final store = _store = context.read<AppStore>();
    _additionsCtl = TextEditingController(
        text: store.modelSettings.creatorPromptAddendum);
  }

  @override
  void dispose() {
    // Flush any pending debounced edits before tearing down so a fast
    // exit doesn't drop the tail keystrokes.
    _additionsDebounce?.cancel();
    final store = _store;
    final pendingAdditions = _additionsCtl.text;
    if (store.modelSettings.creatorPromptAddendum != pendingAdditions) {
      scheduleMicrotask(() {
        final ms = store.modelSettings;
        ms.creatorPromptAddendum = pendingAdditions;
        store.updateModelSettings(ms);
      });
    }
    _additionsCtl.dispose();
    super.dispose();
  }

  void _scheduleAdditionsCommit() {
    _additionsDebounce?.cancel();
    _additionsDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final store = context.read<AppStore>();
      final ms = store.modelSettings;
      ms.creatorPromptAddendum = _additionsCtl.text;
      store.updateModelSettings(ms);
    });
  }

  void _clearAdditions() {
    setState(() => _additionsCtl.text = '');
    _additionsDebounce?.cancel();
    final store = context.read<AppStore>();
    final ms = store.modelSettings;
    ms.creatorPromptAddendum = '';
    store.updateModelSettings(ms);
  }

  @override
  Widget build(BuildContext context) {
    final additionsTokens = formatApproxTokens(_additionsCtl.text);
    final hasAdditions = _additionsCtl.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ajustes del creador'),
        actions: [
          if (hasAdditions)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: TextButton(
                onPressed: _clearAdditions,
                child: const Text('Borrar indicaciones adicionales'),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // 1. Recommended models banner — sits at the very top so
          //    nobody misses it. Two distinct recommendations: one
          //    for the architect text model (the creator side), one
          //    for the vision model (image analysis).
          const _ModelRecommendationsBanner(),
          const SizedBox(height: 14),

          // 2. Your additions — custom architect rules appended at
          //    the end of the system prompt.
          //
          // Wave CY.18.36: the About Me card that used to sit here
          // moved to the Profile screen — it's now pure personal bio,
          // not architect context. The architect customisation lives
          // entirely in this card.
          _YourAdditionsCard(
            controller: _additionsCtl,
            onChanged: (_) {
              _scheduleAdditionsCommit();
              setState(() {});
            },
            tokens: additionsTokens,
          ),
          const SizedBox(height: 16),

          // Wave CY.18.192: the creator sampling knobs (max tokens +
          // three temperatures) moved here from the deleted Model
          // Settings screen. They only affect calls made inside the
          // Creator (design chat, image analysis, sheet update), so
          // they belong next to the architect customisation rather than
          // mixed in with the chat sampling defaults (now on Presets).
          // Collapsed by default — most users never need to touch them.
          const _GenerationSettingsCard(),
          const SizedBox(height: 16),

          // 3. Architect prompt preset — the active forkable
          //    CreatorPreset. Wave CY.18.108: replaces the old
          //    read-only base-prompt viewers. Shows which preset the
          //    Creator runs on and lets the user fork/edit it (opens
          //    the shared CreatorPresetsScreen manager).
          _SectionHeader('Instrucción del arquitecto'),
          const SizedBox(height: 6),
          const _ArchitectPresetCard(),

          const SizedBox(height: 8),

          // 4. How it works — collapsible help. Content lifted from
          //    the old standalone help screen, minus the now-redundant
          //    "Provider sign-up links" button (Bug #8 — value unclear,
          //    most users find their own way to a provider site).
          _HowItWorksCard(),
        ],
      ),
    );
  }
}

/// Section header used between cards. Small uppercase label, primary
/// colour, matches the existing inline header style elsewhere.
class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, top: 4, bottom: 4),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: EmberColors.primary,
          fontWeight: FontWeight.w700,
          fontSize: 11,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

/// Wave CY.18.32: recommended-models banner at the top of the screen.
/// Pre-Wave this info was buried inside a long help screen — most
/// users never saw it and ended up using GPT/Claude for the Creator,
/// hitting refusals, and assuming the app was broken.
class _ModelRecommendationsBanner extends StatelessWidget {
  const _ModelRecommendationsBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: EmberColors.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: EmberColors.primary.withValues(alpha: 0.45),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.recommend_outlined,
                  size: 18, color: EmberColors.primary),
              SizedBox(width: 8),
              Text(
                'MODELOS RECOMENDADOS',
                style: TextStyle(
                  color: EmberColors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Para el creador de personajes (esta pantalla)',
            style: TextStyle(
              color: EmberColors.textHigh,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Text(
              'DeepSeek V4 Pro es el modelo recomendado para el creador. Otros modelos de la familia DeepSeek también pueden funcionar.',
              style: TextStyle(
                color: EmberColors.textHigh,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Para visión (análisis de imágenes al crear fichas)',
            style: TextStyle(
              color: EmberColors.textHigh,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: EdgeInsets.only(left: 6),
            child: Text(
              'Para visión, Qwen 3.6 Plus Uncensored está disponible en Venice y NanoGPT.',
              style: TextStyle(
                color: EmberColors.textHigh,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: EmberColors.bgDeep.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline,
                    size: 13, color: EmberColors.textMid),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Configúralos en Más → Conexiones API. Puedes elegir proveedores independientes para el creador y visión.',
                    style: TextStyle(
                      color: EmberColors.textMid,
                      fontSize: 11.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Custom rules appended to the architect's prompt. Power-user knob.
class _YourAdditionsCard extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String? tokens;
  const _YourAdditionsCard({
    required this.controller,
    required this.onChanged,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Tus indicaciones adicionales',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                if (tokens != null && tokens!.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: EmberColors.bgDeep,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: EmberColors.stroke, width: 1),
                    ),
                    child: Text(
                      tokens!,
                      style: TextStyle(
                        color: EmberColors.textDim,
                        fontSize: 10,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Reglas personalizadas que se añaden a las instrucciones del arquitecto. Por ejemplo, el idioma de respuesta o las pautas de estilo.',
              style: TextStyle(
                color: EmberColors.textMid,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              onChanged: onChanged,
              minLines: 5,
              maxLines: 10,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText:
                    'Escribe reglas, pautas de estilo o preferencias de idioma. Déjalo vacío para usar las instrucciones base.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wave CY.18.192: the creator sampling knobs, moved here from the
/// deleted Model Settings screen. These only affect calls made inside
/// the Character Creator — the regular chat ignores them entirely and
/// uses the global "Default generation" defaults (now on the Presets
/// screen). Wrapped in an [ExpansionTile], collapsed by default, since
/// the shipped defaults work for almost everyone.
///
/// Stateful: holds a working `_draft` ModelSettings (clone-mutate-commit,
/// same pattern as the old Model Settings screen) so each slider drag
/// updates instantly and persists on release. Only the four creator
/// fields are edited; everything else round-trips untouched.
class _GenerationSettingsCard extends StatefulWidget {
  const _GenerationSettingsCard();

  @override
  State<_GenerationSettingsCard> createState() =>
      _GenerationSettingsCardState();
}

class _GenerationSettingsCardState extends State<_GenerationSettingsCard> {
  late ModelSettings _draft;

  @override
  void initState() {
    super.initState();
    _draft = context.read<AppStore>().modelSettings.copy();
  }

  // Copy the four creator knobs we own onto the LIVE store object rather
  // than replacing it with `_draft`. The "Your additions" textarea on
  // this same screen debounces edits straight onto `store.modelSettings`
  // — replacing the whole object here would clobber a pending addendum
  // edit (the draft was cloned at initState with the old addendum).
  void _commit() {
    final store = context.read<AppStore>();
    final ms = store.modelSettings;
    ms.creatorMaxTokens = _draft.creatorMaxTokens;
    ms.creatorTemperature = _draft.creatorTemperature;
    ms.visionTemperature = _draft.visionTemperature;
    ms.sheetTemperature = _draft.sheetTemperature;
    ms.creatorDescriptionSize = _draft.creatorDescriptionSize;
    store.updateModelSettings(ms);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        leading: Icon(Icons.tune, color: EmberColors.primary, size: 20),
        title: const Text('Ajustes de generación',
            style: TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          'Parámetros de muestreo del creador para chat, análisis de imágenes y actualización de ficha.',
          style: TextStyle(color: EmberColors.textMid, fontSize: 12),
        ),
        children: [
          // Wave CY.18.265: DESIRED size of the generated Description (char +
          // persona). A soft target, NOT the token cap below.
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Extensión de la descripción',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  'Extensión aproximada de las descripciones de personajes y perfiles. Estándar conserva la longitud habitual.',
                  style: TextStyle(color: EmberColors.textMid, fontSize: 12),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<CreatorDescriptionSize>(
                    segments: const [
                      ButtonSegment(
                          value: CreatorDescriptionSize.concise,
                          label: Text('Concisa')),
                      ButtonSegment(
                          value: CreatorDescriptionSize.standard,
                          label: Text('Estándar')),
                      ButtonSegment(
                          value: CreatorDescriptionSize.detailed,
                          label: Text('Detallada')),
                      ButtonSegment(
                          value: CreatorDescriptionSize.veryDetailed,
                          label: Text('Máxima')),
                    ],
                    selected: {_draft.creatorDescriptionSize},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) {
                      setState(() => _draft.creatorDescriptionSize = s.first);
                      _commit();
                    },
                    style: ButtonStyle(
                      backgroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.selected)
                              ? EmberColors.primary
                              : EmberColors.bgElevated),
                      foregroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.selected)
                              ? Colors.white
                              : EmberColors.textMid),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          SliderCard(
            label: 'Máximo de tokens del creador',
            subtitle:
                'Límite de las tres llamadas del creador. Los modelos de razonamiento pueden consumir miles de tokens al pensar.',
            value: _draft.creatorMaxTokens.toDouble(),
            min: 1024,
            max: 32768,
            divisions: 62,
            display: _draft.creatorMaxTokens.toString(),
            onChanged: (v) =>
                setState(() => _draft.creatorMaxTokens = v.round()),
            onChangeEnd: (_) => _commit(),
          ),
          SliderCard(
            label: 'Temperatura · chat del creador',
            subtitle:
                'Conversación de diseño con el asistente. El valor predeterminado es 0.95. Usa valores menores para respuestas más enfocadas.',
            value: _draft.creatorTemperature,
            min: 0,
            max: 2,
            divisions: 40,
            display: _draft.creatorTemperature.toStringAsFixed(2),
            onChanged: (v) => setState(() => _draft.creatorTemperature = v),
            onChangeEnd: (_) => _commit(),
          ),
          SliderCard(
            label: 'Temperatura · análisis de imágenes',
            subtitle:
                'La llamada de visión describe las imágenes adjuntas. Mantén el valor bajo (0.3–0.5) para favorecer la precisión.',
            value: _draft.visionTemperature,
            min: 0,
            max: 1.5,
            divisions: 30,
            display: _draft.visionTemperature.toStringAsFixed(2),
            onChanged: (v) => setState(() => _draft.visionTemperature = v),
            onChangeEnd: (_) => _commit(),
          ),
          SliderCard(
            label: 'Temperatura · actualización de ficha',
            subtitle:
                'La combinación estructurada en JSON actualiza el lienzo después de cada turno. Los valores cercanos a cero facilitan el análisis.',
            value: _draft.sheetTemperature,
            min: 0,
            max: 1,
            divisions: 20,
            display: _draft.sheetTemperature.toStringAsFixed(2),
            onChanged: (v) => setState(() => _draft.sheetTemperature = v),
            onChangeEnd: (_) => _commit(),
          ),
        ],
      ),
    );
  }
}

/// Wave CY.18.108: the active forkable architect-prompt preset, shown
/// inline in Character Creator. Replaces the three old read-only
/// `_BasePromptSection` viewers AND the standalone "Creator Prompts"
/// More entry.
///
/// Shows the active [CreatorPreset] (name + DEFAULT badge when locked +
/// a one-line preview of its character prompt) and a button that opens
/// the shared [CreatorPresetsScreen] manager to fork/edit/switch
/// presets. The locked "Pyre Default" stays read-only there; the user
/// copies it to get an editable fork. The runtime already swaps the
/// base architect prompt from whichever preset is active
/// (`_architectPromptForSession`), so this card only surfaces that
/// choice — it does not change generation behaviour.
class _ArchitectPresetCard extends StatelessWidget {
  const _ArchitectPresetCard();

  @override
  Widget build(BuildContext context) {
    // Watch the store so the active-preset name/badge refresh in place
    // after the user forks or switches presets in the manager.
    final store = context.watch<AppStore>();
    final active = store.activeCreatorPreset;
    final locked = active?.locked ?? true;
    final name = active?.name ?? 'Pyre Default';
    final preview = _presetPreview(active);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  locked ? Icons.lock_outline : Icons.layers_outlined,
                  size: 18,
                  color: EmberColors.primary,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                ),
                if (locked) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: EmberColors.primary.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                          color:
                              EmberColors.primary.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      'PREDETERMINADO',
                      style: TextStyle(
                        color: EmberColors.primary,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Instrucciones base para crear personajes, escenarios y editar fichas. Pyre Default es de solo lectura.',
              style: TextStyle(
                color: EmberColors.textMid,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            if (preview != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: EmberColors.bgElevated,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: EmberColors.stroke, width: 1),
                ),
                child: Text(
                  preview,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: EmberColors.textHigh,
                    fontSize: 11,
                    height: 1.4,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const CreatorPresetsScreen()),
                ),
                icon: const Icon(Icons.tune, size: 18),
                label: Text(locked ? 'Duplicar o cambiar preajuste'
                    : 'Administrar preajustes de instrucciones'),
                style: TextButton.styleFrom(
                  foregroundColor: EmberColors.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One-line preview of the preset's character prompt (collapsed
  /// whitespace), or null when there's nothing to show.
  static String? _presetPreview(CreatorPreset? p) {
    if (p == null) return null;
    final src = p.characterPrompt.trim();
    if (src.isEmpty) return null;
    return src.replaceAll(RegExp(r'\s+'), ' ');
  }
}

/// Wave CY.18.32: collapsible help card. Distilled from the old
/// CharacterCreatorHelpScreen, with the model-recommendation content
/// removed (it's the prominent banner at the top of this screen now)
/// and the Provider Sign-up Links button removed entirely (Bug #8 —
/// the button was a low-value extra step; people who want providers
/// can search). What stays: how the conversation phases work, attach
/// buttons, NSFW guidance, tips, and the troubleshooting bullets.
///
/// Wave CY.18.201: expanded with the "What the Character Creator is"
/// overview and "The four conversation phases" sections, moved here
/// from CharacterCreatorHelpScreen (which is now a concise tips-only
/// quick-reference). This card is now the canonical long-form docs
/// surface; the in-Creator "?" help is actionable-tips-only.
// Wave CY.18.206: this card now delegates ALL rendering to the shared
// [HowItWorksCard] widget (lib/widgets/how_it_works_card.dart) — the
// same renderer the Long-term Memory / Live Sheet / Script explainers
// use. The content below is unchanged from the previous inline version
// (just restructured into HowItWorksSection blocks), so the Creator card
// renders byte-identical to before.
class _HowItWorksCard extends StatelessWidget {
  const _HowItWorksCard();

  @override
  Widget build(BuildContext context) {
    return const HowItWorksCard(
      title: 'Cómo funciona el creador de personajes',
      subtitle: 'Qué es, sus fases, modos, consejos y solución de problemas.',
      sections: [
        // 0. Entry-point overview — what the Creator is.
        HowItWorksSection('Qué es el creador de personajes', [
          HowItWorksBlock.paragraph(
              'Abre Biblioteca y pulsa +. Hay tres formas de crear una tarjeta.\n• Crear con el asistente de IA.\n• Crear manualmente con control de todos los campos.\n• Importar PNG, JSON o una URL.\n\nCon la IA puedes describir el personaje y responder preguntas para completar la ficha.'),
        ]),

        // 0b. How a session flows (structured build — the old GREETING/
        // BUILD-UP/GENERATE/REFINE phase model + "Generate" button were
        // retired with the deterministic build).
        HowItWorksSection('Cómo transcurre una sesión', [
          HowItWorksBlock.paragraph(
              '1) **Conversar** · describe el nombre, la especie o el arquetipo. La IA hará preguntas y la ficha seguirá vacía mientras conversan.\n\n2) **Crear** · cuando estés listo, indícalo o escribe /build. La IA escribe toda la tarjeta en varias pasadas automáticas.\n\n3) **Revisar** · lee la ficha en el lienzo y pulsa cualquier campo para editarlo.\n\n4) **Afinar o guardar** · pide cambios puntuales o guarda la tarjeta en tu biblioteca.'),
        ]),

        // 1. Building modes — what the new-session picker offers.
        HowItWorksSection('Qué puedes crear', [
          HowItWorksBlock.paragraph(
              'Al iniciar una sesión eliges qué quieres crear.'),
          HowItWorksBlock.bullet(
              '**Personaje** · una identidad para juegos de rol, con nombre, aspecto, voz, personalidad y preferencias.'),
          HowItWorksBlock.bullet(
              '**Escenario** · un entorno con narrador que da voz a personajes secundarios y describe escenas. Úsalo para crear mundos o lugares.'),
          HowItWorksBlock.bullet(
              'Los **libros de conocimientos** se crean desde su sección de la biblioteca. Durante la creación de personajes también puedes preparar entradas.'),
          HowItWorksBlock.paragraph(
              '**Editar con IA** abre un personaje o perfil existente. Cada mensaje solicita un cambio parcial y conserva el formato original de la tarjeta salvo que pidas cambiarlo. Funciona con formatos de SillyTavern, Chub y JanitorAI.'),
        ]),

        // Wave CY.18.101: guided flow removed — single freeform flow.
        HowItWorksSection('Cómo se crea la ficha', [
          HowItWorksBlock.paragraph(
              'El arquitecto escribe la ficha en varias pasadas automáticas. Verás el contador de progreso y no tendrás que confirmar cada paso. Puede tardar unos minutos según el proveedor y continuar en segundo plano al minimizar la aplicación.'),
        ]),

        // 3. What gets built. (Wave CY.18.112: de-jargoned — the
        // user-facing help no longer exposes the internal "block"
        // scaffolding; it just describes the card's contents.)
        HowItWorksSection('Contenido de la ficha', [
          HowItWorksBlock.paragraph(
              'El arquitecto completa la tarjeta en orden y deja el resumen final, las notas y las etiquetas para el final. Una tarjeta de personaje incluye lo siguiente.'),
          HowItWorksBlock.bullet(
              'Apariencia · aspecto, constitución y rasgos distintivos'),
          HowItWorksBlock.bullet('Personalidad y psicología'),
          HowItWorksBlock.bullet('Habilidades, conocimientos y mundo'),
          HowItWorksBlock.bullet(
              'Inicio · escenario, primer mensaje y ejemplos'),
          HowItWorksBlock.bullet(
              'Frase breve, notas del creador y etiquetas'),
          HowItWorksBlock.paragraph(
              'Una tarjeta de escenario se centra en el mundo, sus reglas, los personajes secundarios, la escena inicial y las notas finales.'),
          HowItWorksBlock.paragraph(
              'La creación automática no escribe saludos alternativos. Añádelos después de guardar en Avanzado → Saludos alternativos.'),
        ]),

        // 4. Your additions reach the architect.
        //
        // Wave CY.18.92: About Me used to feed here as "soft
        // context" but Wave CY.18.36 demoted it to pure personal
        // bio on the Profile screen. The architect now ONLY sees
        // Your additions — keeping the help text in sync.
        HowItWorksSection('Tus indicaciones adicionales', [
          HowItWorksBlock.paragraph(
              'El texto de la parte superior se añade como reglas obligatorias a las instrucciones de cada sesión.'),
          HowItWorksBlock.bullet(
              'Puedes indicar reglas de estilo o comportamiento, por ejemplo, el idioma de respuesta o el tipo de escenario. Estas reglas sustituyen los valores predeterminados del arquitecto.'),
          HowItWorksBlock.bullet(
              'Si lo dejas vacío, las instrucciones base no cambian.'),
          HowItWorksBlock.paragraph(
              'La sección Acerca de mí de tu perfil no se envía al arquitecto. Es una biografía local.'),
        ]),

        // 5. Attach buttons.
        HowItWorksSection('Botones para adjuntar', [
          HowItWorksBlock.paragraph(
              'En la barra de entrada hay tres iconos antes del campo de texto.'),
          HowItWorksBlock.bullet(
              '**Imagen** · elige una referencia. El modelo de visión describe el personaje o escenario y el arquitecto utiliza esa descripción como contexto. Necesitas un proveedor con visión.'),
          HowItWorksBlock.bullet(
              '**Tarjeta de personaje** · elige un PNG o JSON chara_card_v2. Sus metadatos se incorporan a la conversación para editarla o usarla como referencia.'),
          HowItWorksBlock.bullet(
              '**Documento** · elige un TXT, MD o PDF. Se incorpora todo el texto. Los PDF escaneados requieren reconocimiento de texto, que aún no está disponible.'),
        ]),

        // 6. After the card is built.
        HowItWorksSection('Después de crear la tarjeta', [
          HowItWorksBlock.paragraph(
              'Cuando termine la ficha podrás realizar las siguientes acciones.'),
          HowItWorksBlock.bullet(
              '**Guardar tarjeta** · guárdala en la biblioteca de personajes. El avatar predeterminado será la imagen de referencia o un marcador. Después podrás iniciar un chat.'),
          HowItWorksBlock.bullet(
              '**Pedir una instrucción para imágenes** · se generan texto natural para GPT Image, Midjourney o Flux y etiquetas Danbooru para SDXL, Pony o Illustrious. Tamaño vertical recomendado de 768 × 1280.'),
          HowItWorksBlock.bullet(
              '**Añadir saludos alternativos** · después de guardar, agrégalos en Avanzado → Saludos alternativos. Cada saludo puede tener una perspectiva, hora o tono diferentes.'),
          HowItWorksBlock.bullet(
              '**Seguir editando por chat** · los mensajes posteriores se interpretan como cambios parciales, igual que en Editar con IA.'),
        ]),

        // 7. Background generation.
        HowItWorksSection('Generación en segundo plano', [
          HowItWorksBlock.paragraph(
              'La creación completa suele tardar unos minutos. Cada pasada puede tomar de 30 a 90 segundos. Un servicio en primer plano mantiene la generación al minimizar la aplicación o apagar la pantalla. Aparece una notificación mientras está activa.'),
          HowItWorksBlock.bullet(
              'Pulsa **Detener** en el mensaje del asistente para cancelar. La generación no se reanuda automáticamente.'),
          HowItWorksBlock.bullet(
              'Pulsa **Reintentar** en el último mensaje del asistente para regenerar la sección reciente. Se restaura el lienzo anterior al turno.'),
        ]),

        // 8. Tips.
        HowItWorksSection('Consejos útiles', [
          HowItWorksBlock.bullet(
              'Empieza con una idea general. Una descripción como «princesa rota, fría por fuera y sensible por dentro» ofrece contexto al arquitecto.'),
          HowItWorksBlock.bullet(
              'Si tienes una imagen de referencia, adjúntala primero. Su descripción servirá de contexto en las preguntas posteriores.'),
          HowItWorksBlock.bullet(
              'Al pedir cambios, sé específico. «Cambia su edad a 22» ofrece más precisión que «hazla mayor».'),
          HowItWorksBlock.bullet(
              'Si el asistente evita ciertas solicitudes, revisa las limitaciones del modelo o proveedor y las recomendaciones de esta pantalla.'),
          HowItWorksBlock.bullet(
              'El modo libre reconoce la intención de crear en cualquier idioma. Puedes indicar cuándo generar la ficha o escribir /build.'),
        ]),

        // 9. NSFW reality.
        HowItWorksSection('Notas sobre los modelos', [
          HowItWorksBlock.paragraph(
              'La calidad y las restricciones de las respuestas dependen del modelo elegido. Tú decides qué proveedor usar.'),
        ]),

        // 10. Troubleshooting.
        HowItWorksSection('Solución de problemas', [
          HowItWorksBlock.bullet(
              '**«No hay proveedor configurado»** · abre Más → Conexiones API y añade uno. Puedes asignar proveedores distintos al creador y a visión.'),
          HowItWorksBlock.bullet(
              '**«Falló el análisis de imagen»** · comprueba que el proveedor de visión admita imágenes.'),
          HowItWorksBlock.bullet(
              '**«El arquitecto indicó que terminó, pero no escribió los datos estructurados»** · prueba otro modelo que siga mejor las instrucciones. Pyre reintenta hasta tres veces.'),
          HowItWorksBlock.bullet(
              '**«La tarjeta cambió demasiado tras una edición»** · el modelo puede haber ignorado la instrucción de conservar los campos. Prueba otro modelo.'),
          HowItWorksBlock.bullet(
              '**«La generación tarda demasiado»** · aumenta el máximo de tokens del creador y comprueba que la notificación del servicio siga activa.'),
          HowItWorksBlock.bullet(
              '**«La tarjeta importada cambió de formato»** · Editar con IA debe conservar el formato W++, prosa, XML o líneas etiquetadas. Prueba otro modelo si el cambio persiste.'),
          HowItWorksBlock.bullet(
              '**«El arquitecto repite un campo completo»** · pulsa Reintentar una vez. Si persiste, indícale que continúe con los campos pendientes.'),
        ]),
      ],
    );
  }
}
