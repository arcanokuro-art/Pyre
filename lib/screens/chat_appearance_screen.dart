// Wave CY.18.202 — "Customize Chat" sub-screen.
//
// Holds the AESTHETIC / display options lifted out of the old flat
// Chat Settings screen:
//   • Bubble opacity
//   • Chat background (source + opacity, custom upload)
//   • Hide model reasoning  (display-side, not generation)
//
// Behaviour is unchanged from the pre-split Chat Settings — the section
// widgets were moved verbatim, still binding to the same
// `ChatSettings` fields and persisting via `updateChatSettings`.
//
// Wave CY.18.203 will add a background-fit picker here — there is room
// inside the "Chat background" card for it.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/attachment_store.dart';
import '../services/image_pick.dart';
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/how_it_works_card.dart';
import '../widgets/bubble_color_row.dart';
import '../widgets/lightbox.dart';

class ChatAppearanceScreen extends StatefulWidget {
  const ChatAppearanceScreen({super.key});

  @override
  State<ChatAppearanceScreen> createState() => _ChatAppearanceScreenState();
}

class _ChatAppearanceScreenState extends State<ChatAppearanceScreen> {
  late ChatSettings _draft;

  @override
  void initState() {
    super.initState();
    // Customization audit 2026-07-15 (same class the Behaviors screen fixed):
    // the old manual field-by-field draft copied 15 of ChatSettings' 16
    // fields — it omitted `systemNoteEnabled`, and `updateChatSettings` does
    // a FULL replace, so nudging ANY slider here silently reset the System
    // note toggle to its constructor default (false). copyWith() carries
    // every field, including ones added later — this bug can't regrow.
    _draft = context.read<AppStore>().chatSettings.copyWith();
  }

  // Bubble palette + swatch row extracted to widgets/bubble_color_row.dart
  // (2026-07-15) so the character editor's per-character tint shares them.

  /// Wave CK: pick an image from device storage and stash as base64
  /// data URL on the draft. Same pattern as character avatar uploads.
  Future<void> _pickCustomBackground() async {
    final picked = await pickOneImage();
    if (picked == null || !mounted) return;
    final bytes = picked.bytes;
    // B-2 / H-6: externalise into the AttachmentStore (pyre:// ref) instead of
    // inline base64 (web falls back to a data URL).
    final ref = await externalizeImageBytes(bytes);
    if (!mounted) return;
    setState(() {
      _draft.customBackgroundDataUrl = ref;
      _draft.backgroundSource = ChatBackgroundSource.custom;
    });
    _commit();
  }

  void _commit() => context.read<AppStore>().updateChatSettings(_draft);

  /// Wave CK: display label for each background source option.
  String _bgLabel(ChatBackgroundSource s) {
    switch (s) {
      case ChatBackgroundSource.characterAvatar:
        return 'Avatar del personaje';
      case ChatBackgroundSource.personaAvatar:
        return 'Avatar del perfil';
      case ChatBackgroundSource.custom:
        return 'Imagen personalizada';
      case ChatBackgroundSource.none:
        return 'Ninguno, tema oscuro';
      case ChatBackgroundSource.dynamic:
        return 'Según la escena (dinámico)';
    }
  }

  /// Wave CK: one-line explanation under each radio option.
  String _bgSubtitle(ChatBackgroundSource s) {
    switch (s) {
      case ChatBackgroundSource.characterAvatar:
        return 'El retrato del personaje principal aparece detrás del chat.';
      case ChatBackgroundSource.personaAvatar:
        return 'Usa el avatar de tu perfil activo o el del personaje si no hay perfil.';
      case ChatBackgroundSource.custom:
        return 'Sube tu propia imagen. Se guardará con los datos de la aplicación.';
      case ChatBackgroundSource.none:
        return 'Sin imagen de fondo. Las burbujas aparecen sobre el fondo de la aplicación.';
      case ChatBackgroundSource.dynamic:
        return 'El fondo sigue automáticamente la escena conforme avanza la historia usando tu modelo.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Personalizar chat')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // ── How it works ──────────────────────────────────────────────
          const HowItWorksCard(
            title: 'Cómo funciona la personalización del chat',
            subtitle: 'Burbujas, fondo y modo adaptado a la escena.',
            sections: [
              HowItWorksSection('Qué es', [
                HowItWorksBlock.paragraph(
                    'Estos ajustes controlan el **aspecto** de los chats, incluidas las burbujas, el fondo y el modo de escena.'),
              ]),
              HowItWorksSection('Burbujas', [
                HowItWorksBlock.bullet(
                    '**Opacidad** · qué tan visible es el fondo del mensaje sobre el fondo del chat.'),
                HowItWorksBlock.bullet(
                    '**Burbujas de mensajes** · colores independientes para ti y el personaje, radio, borde y tamaño del texto.'),
              ]),
              HowItWorksSection('Fondo', [
                HowItWorksBlock.bullet(
                    'Elige qué aparece detrás de las burbujas, como el **avatar del personaje**, tu **avatar de perfil** o una imagen.'),
                HowItWorksBlock.bullet(
                    '**Escena dinámica** · el fondo sigue la historia automáticamente conforme cambia la escena.'),
                // Customization audit 2026-07-15: the chat-menu item this
                // pointed at is labeled "Chat background" — the old
                // "Customize chat" name no longer exists there (written-paths
                // debt, the design-study class).
                HowItWorksBlock.paragraph(
                    'Para actualizar la escena manualmente o corregir la ubicación, abre el menú del chat → **Fondo del chat**.'),
              ]),
              HowItWorksSection('Razonamiento', [
                HowItWorksBlock.bullet(
                    '**Ocultar razonamiento** · oculta los bloques <think>…</think> de modelos como DeepSeek-R1 sin afectar la generación.'),
              ]),
            ],
          ),
          const SizedBox(height: 8),
          Card(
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
                            const Text('Opacidad de las burbujas',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text(
                              'Qué tan visible es el fondo de los mensajes sobre la ilustración.',
                              style: TextStyle(
                                  color: EmberColors.textMid, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${(_draft.bubbleAlpha * 100).round()}%',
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
                      thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 8),
                    ),
                    child: Slider(
                      value: _draft.bubbleAlpha,
                      min: 0,
                      max: 1,
                      divisions: 20,
                      activeColor: EmberColors.primary,
                      onChanged: (v) =>
                          setState(() => _draft.bubbleAlpha = v),
                      onChangeEnd: (_) => _commit(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Pyre 1.1 — F2: chat bubble customization (separate user vs AI
          // color, corner radius, border, text size, backdrop blur). Every
          // control defaults to the current look, so leaving this card alone
          // keeps bubbles exactly as they are today.
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Burbujas de mensajes',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    'Ajusta el aspecto de las burbujas. Deja todo igual para usar el estilo predeterminado.',
                    style: TextStyle(
                        color: EmberColors.textMid, fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  // User bubble color
                  const Text('Color de tu burbuja',
                      style: TextStyle(fontSize: 13)),
                  const SizedBox(height: 6),
                  BubbleColorRow(
                    selected: _draft.userBubbleColor,
                    palette: kBubbleColorPalette,
                    onPick: (argb) {
                      setState(() => _draft.userBubbleColor = argb);
                      _commit();
                    },
                  ),
                  const SizedBox(height: 16),
                  // AI bubble color
                  const Text('Color de la burbuja del personaje',
                      style: TextStyle(fontSize: 13)),
                  const SizedBox(height: 6),
                  BubbleColorRow(
                    selected: _draft.aiBubbleColor,
                    palette: kBubbleColorPalette,
                    onPick: (argb) {
                      setState(() => _draft.aiBubbleColor = argb);
                      _commit();
                    },
                  ),
                  const SizedBox(height: 16),
                  // Corner radius
                  _SliderRow(
                    label: 'Radio de las esquinas',
                    value: _draft.bubbleCornerRadius,
                    min: 0,
                    max: 24,
                    divisions: 24,
                    valueLabel:
                        '${_draft.bubbleCornerRadius.round()}',
                    onChanged: (v) =>
                        setState(() => _draft.bubbleCornerRadius = v),
                    onChangeEnd: () => _commit(),
                  ),
                  // Border width
                  _SliderRow(
                    label: 'Grosor del borde',
                    value: _draft.bubbleBorderWidth,
                    min: 0,
                    max: 3,
                    divisions: 6,
                    valueLabel:
                        _draft.bubbleBorderWidth.toStringAsFixed(1),
                    onChanged: (v) =>
                        setState(() => _draft.bubbleBorderWidth = v),
                    onChangeEnd: () => _commit(),
                  ),
                  // Border color — only meaningful when a border is drawn.
                  if (_draft.bubbleBorderWidth > 0) ...[
                    const SizedBox(height: 4),
                    const Text('Color del borde',
                        style: TextStyle(fontSize: 13)),
                    const SizedBox(height: 6),
                    BubbleColorRow(
                      selected: _draft.bubbleBorderColor,
                      palette: kBubbleColorPalette,
                      onPick: (argb) {
                        setState(() => _draft.bubbleBorderColor = argb);
                        _commit();
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                  // Bubble text size
                  _SliderRow(
                    label: 'Tamaño del texto',
                    value: _draft.bubbleTextScale,
                    min: 0.8,
                    max: 1.4,
                    divisions: 12,
                    valueLabel:
                        '${(_draft.bubbleTextScale * 100).round()}%',
                    onChanged: (v) =>
                        setState(() => _draft.bubbleTextScale = v),
                    onChangeEnd: () => _commit(),
                  ),
                  // Bubble font (customization audit 2026-07-15, owner-
                  // approved): platform generic families only — no bundled
                  // assets, no new deps. Chip labels render IN their family
                  // so the row previews itself.
                  const SizedBox(height: 8),
                  Text('Fuente de la burbuja',
                      style: TextStyle(
                          color: EmberColors.textMid, fontSize: 13)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final opt in const <(String, String?)>[
                        ('Predeterminada', null),
                        ('Con remates', 'serif'),
                        ('Monoespaciada', 'monospace'),
                      ])
                        ChoiceChip(
                          label: Text(opt.$1,
                              style: TextStyle(fontFamily: opt.$2)),
                          selected: _draft.bubbleFontFamily == opt.$2,
                          selectedColor:
                              EmberColors.primary.withValues(alpha: 0.25),
                          onSelected: (_) {
                            setState(() => _draft.bubbleFontFamily = opt.$2);
                            _commit();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Background blur (frosted glass behind the bubble)
                  _SliderRow(
                    label: 'Desenfoque del fondo',
                    value: _draft.bubbleBlurSigma,
                    min: 0,
                    max: 12,
                    divisions: 12,
                    valueLabel: '${_draft.bubbleBlurSigma.round()}',
                    onChanged: (v) =>
                        setState(() => _draft.bubbleBlurSigma = v),
                    onChangeEnd: () => _commit(),
                  ),
                ],
              ),
            ),
          ),
          // Wave CK: chat background picker. Default is the primary
          // character's avatar (the legacy behaviour); the user can
          // switch to the active persona's avatar, upload a custom
          // image, or disable the backdrop entirely. Custom image
          // upload also bumps the source to `custom` so the picker
          // stays consistent.
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Fondo del chat',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    'Imagen que aparece detrás de las burbujas, si la hay.',
                    style: TextStyle(
                        color: EmberColors.textMid, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  // Wave CK: RadioGroup wraps the radio tiles —
                  // the modern Flutter API (3.32+). Each tile is a
                  // bare Radio inside a ListTile so we control the
                  // layout (icon + subtitle + dense) without the
                  // deprecated RadioListTile.groupValue.
                  RadioGroup<ChatBackgroundSource>(
                    groupValue: _draft.backgroundSource,
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _draft.backgroundSource = v);
                      _commit();
                    },
                    child: Column(
                      children: [
                        // Customization audit 2026-07-15: explicit order
                        // matching the per-chat sheet (customize_chat_sheet)
                        // — iterating enum .values put None BEFORE
                        // Scene-aware here while the per-chat picker users
                        // cross-reference lists it after, a small
                        // consistency hit between the two screens.
                        for (final source in const <ChatBackgroundSource>[
                          ChatBackgroundSource.characterAvatar,
                          ChatBackgroundSource.personaAvatar,
                          ChatBackgroundSource.custom,
                          ChatBackgroundSource.dynamic,
                          ChatBackgroundSource.none,
                        ])
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            leading: Radio<ChatBackgroundSource>(
                              value: source,
                              activeColor: EmberColors.primary,
                            ),
                            title: Text(_bgLabel(source)),
                            subtitle: Text(
                              _bgSubtitle(source),
                              style: TextStyle(
                                  color: EmberColors.textMid, fontSize: 11),
                            ),
                            onTap: () {
                              setState(
                                  () => _draft.backgroundSource = source);
                              _commit();
                            },
                          ),
                      ],
                    ),
                  ),
                  if (_draft.backgroundSource ==
                      ChatBackgroundSource.custom) ...[
                    const SizedBox(height: 4),
                    // B-2 / H-6: the custom background is now usually a
                    // `pyre://` ref (externalised on pick), so resolve it via
                    // the shared image resolver rather than a raw base64Decode
                    // (which would throw on a non-data: URL).
                    if (_draft.customBackgroundDataUrl != null &&
                        Lightbox.resolveImage(
                                _draft.customBackgroundDataUrl) !=
                            null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image(
                            image: Lightbox.resolveImage(
                                _draft.customBackgroundDataUrl)!,
                            height: 120,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    Row(
                      children: [
                        ElevatedButton.icon(
                          icon: const Icon(Icons.upload, size: 16),
                          label: Text(_draft.customBackgroundDataUrl ==
                                  null
                              ? 'Elegir imagen'
                              : 'Reemplazar imagen'),
                          onPressed: _pickCustomBackground,
                        ),
                        const SizedBox(width: 8),
                        if (_draft.customBackgroundDataUrl != null)
                          TextButton.icon(
                            icon: Icon(Icons.delete_outline,
                                size: 16, color: EmberColors.danger),
                            label: Text('Quitar',
                                style: TextStyle(
                                    color: EmberColors.danger)),
                            onPressed: () {
                              setState(() {
                                _draft.customBackgroundDataUrl = null;
                              });
                              _commit();
                            },
                          ),
                      ],
                    ),
                  ],
                  if (_draft.backgroundSource !=
                      ChatBackgroundSource.none) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Expanded(
                          child: Text('Opacidad del fondo',
                              style: TextStyle(fontSize: 13)),
                        ),
                        Text(
                          '${(_draft.backgroundOpacity * 100).round()}%',
                          style: TextStyle(
                            color: EmberColors.textMid,
                            fontFeatures: [
                              FontFeature.tabularFigures()
                            ],
                          ),
                        ),
                      ],
                    ),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 8),
                      ),
                      child: Slider(
                        value: _draft.backgroundOpacity,
                        min: 0,
                        max: 1,
                        divisions: 20,
                        activeColor: EmberColors.primary,
                        onChanged: (v) => setState(
                            () => _draft.backgroundOpacity = v),
                        onChangeEnd: (_) => _commit(),
                      ),
                    ),
                    // Wave CY.18.203: background fit picker.
                    const SizedBox(height: 16),
                    const Text('Ajuste del fondo',
                        style: TextStyle(fontSize: 13)),
                    const SizedBox(height: 2),
                    Text(
                      'La opción Contener muestra toda la imagen y resulta útil en ventanas anchas con imágenes verticales.',
                      style: TextStyle(
                          color: EmberColors.textMid, fontSize: 11),
                    ),
                    const SizedBox(height: 8),
                    _BgFitPicker(
                      value: _draft.backgroundFit,
                      onChanged: (f) {
                        setState(() => _draft.backgroundFit = f);
                        _commit();
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
          // Wave CY.18.202: "Hide model reasoning" lands here under
          // Customize Chat — it's a display-side filter (what you see),
          // not a generation behaviour.
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: SwitchListTile(
              title: const Text(
                'Ocultar razonamiento del modelo',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'Oculta los bloques <think>…</think> de modelos de razonamiento sin afectar la generación.',
                style: TextStyle(color: EmberColors.textMid, fontSize: 12),
              ),
              value: _draft.hideReasoning,
              activeThumbColor: EmberColors.primary,
              onChanged: (v) {
                setState(() => _draft.hideReasoning = v);
                _commit();
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Wave CY.18.203: compact row-of-chips picker for [ChatBackgroundFit].
/// Shows a [ChoiceChip] per option — no dialog needed since there are only 4.
class _BgFitPicker extends StatelessWidget {
  final ChatBackgroundFit value;
  final ValueChanged<ChatBackgroundFit> onChanged;
  const _BgFitPicker({required this.value, required this.onChanged});

  static String _label(ChatBackgroundFit f) {
    switch (f) {
      case ChatBackgroundFit.cover:
        return 'Cubrir';
      case ChatBackgroundFit.contain:
        return 'Ajustar';
      case ChatBackgroundFit.fitWidth:
        return 'Ajustar al ancho';
      case ChatBackgroundFit.fill:
        return 'Estirar';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: [
        for (final f in ChatBackgroundFit.values)
          ChoiceChip(
            label: Text(_label(f)),
            selected: value == f,
            selectedColor: EmberColors.primary.withValues(alpha: 0.25),
            onSelected: (_) => onChanged(f),
          ),
      ],
    );
  }
}


/// Pyre 1.1 — F2: a labelled slider row matching the existing "Bubble
/// opacity" layout (label on the left, live value on the right, thin track).
class _SliderRow extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String valueLabel;
  final ValueChanged<double> onChanged;
  final VoidCallback onChangeEnd;
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.valueLabel,
    required this.onChanged,
    required this.onChangeEnd,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: const TextStyle(fontSize: 13)),
            ),
            Text(
              valueLabel,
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
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            activeColor: EmberColors.primary,
            onChanged: onChanged,
            onChangeEnd: (_) => onChangeEnd(),
          ),
        ),
      ],
    );
  }
}
