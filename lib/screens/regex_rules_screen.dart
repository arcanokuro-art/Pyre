// Pyre 1.1 (F4) — Regex (find/replace) management UI.
//
// A list of rules (enable/disable + edit + delete + add-new + import '../services/ui_error_es_mx.dart';
import from a
// SillyTavern regex .json), and a full-screen editor with a LIVE TEST box so
// the user sees the effect of their rule immediately.
//
// All transformation is NON-DESTRUCTIVE — see services/regex_rules.dart. This
// screen only manages the rule list in AppStore.

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/regex_rules.dart';
import '../services/regex_safety.dart';
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/how_it_works_card.dart';

class RegexRulesScreen extends StatelessWidget {
  const RegexRulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    // 2026-07-03: shown in RUN order (sortOrder; ties keep list position) —
    // the same order applyRegexRules executes, so what you see is what runs.
    final rules = regexRulesInOrder(
        store.regexRules.where((r) => !r.deleted).toList(growable: false));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Expresiones regulares (buscar / reemplazar)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_upload_outlined),
            tooltip: 'Importar desde SillyTavern…',
            onPressed: () => _importStRegexFile(context),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Nueva regla',
            onPressed: () => _openEditor(context, null),
          ),
        ],
      ),
      // Wave: the "How it works" explainer is now PERSISTENT at the top
      // (it used to be an EmptyState that vanished once a rule existed).
      // The screen is a single ListView: the card, then either an empty
      // hint or the rule list.
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          const HowItWorksCard(
            title: 'Cómo funcionan las reglas de expresiones regulares',
            subtitle: 'Búsqueda y reemplazo al instante, sin modificar el original.',
            sections: [
              HowItWorksSection('Qué es', [
                HowItWorksBlock.paragraph(
                    'Una **regla de expresión regular** busca y reemplaza texto del chat al instante. Sirve para quitar peculiaridades del modelo o cambiar el formato.'),
              ]),
              HowItWorksSection('Dónde se aplica', [
                HowItWorksBlock.bullet(
                    '**Texto mostrado** · transforma solo la burbuja que ves.'),
                HowItWorksBlock.bullet(
                    '**Instrucción enviada al modelo** · transforma el historial antes de enviarlo.'),
                HowItWorksBlock.bullet(
                    'Una regla puede afectar la **entrada del usuario**, la **salida de IA** o ambas. Elige los flujos y las etapas en el editor.'),
              ]),
              HowItWorksSection('Sin modificar el original', [
                HowItWorksBlock.paragraph(
                    'Tus mensajes guardados **nunca cambian**. Al desactivar o eliminar una regla se recupera el texto original al instante.'),
              ]),
              HowItWorksSection('Crear e importar', [
                HowItWorksBlock.bullet(
                    'Pulsa **+** para escribir una regla y ver su efecto mientras escribes.'),
                HowItWorksBlock.bullet(
                    '**Importa reglas de SillyTavern** con el botón de carga.'),
              ]),
            ],
          ),
          const SizedBox(height: 8),
          if (rules.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 16),
              child: Text(
                'Aún no hay reglas. Pulsa + para crear una.',
                textAlign: TextAlign.center,
                style: TextStyle(color: EmberColors.textDim, fontSize: 13),
              ),
            )
          else
            // 2026-07-03 (owner: "vale"): drag-to-reorder. Rules run top to
            // bottom and chained rules feed each other, so position is
            // behavior — the handle makes it explicit and the new order
            // syncs (sortOrder rides each record's LWW).
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: rules.length,
              // onReorderItem (vs deprecated onReorder) already adjusts
              // newIndex for the removed slot — no manual fix-up.
              onReorderItem: (oldIndex, newIndex) {
                final ordered = [for (final r in rules) r.id];
                final moved = ordered.removeAt(oldIndex);
                ordered.insert(newIndex, moved);
                context.read<AppStore>().reorderRegexRules(ordered);
              },
              itemBuilder: (context, i) {
                final r = rules[i];
                return Padding(
                  key: ValueKey(r.id),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      leading: ReorderableDragStartListener(
                        index: i,
                        child: Icon(Icons.drag_indicator,
                            color: EmberColors.textMid),
                      ),
                      title: Text(
                        r.name.isEmpty ? 'Regla sin nombre' : r.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        _subtitleFor(r),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: EmberColors.textMid),
                      ),
                      onTap: () => _openEditor(context, r),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: r.enabled,
                            onChanged: (v) {
                              final edited = r.clone()..enabled = v;
                              context
                                  .read<AppStore>()
                                  .updateRegexRule(edited);
                            },
                          ),
                          PopupMenuButton<String>(
                            icon: Icon(Icons.more_vert,
                                color: EmberColors.textMid),
                            onSelected: (choice) async {
                              if (choice == 'edit') {
                                _openEditor(context, r);
                              } else if (choice == 'delete') {
                                final ok = await confirmDelete(
                                  context,
                                  title: '¿Eliminar la regla?',
                                  message:
                                      '¿Quitar "${r.name}"? Solo se elimina la regla. Tus mensajes no cambian.',
                                );
                                if (ok && context.mounted) {
                                  context
                                      .read<AppStore>()
                                      .removeRegexRule(r.id);
                                }
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                  value: 'edit', child: Text('Editar')),
                              PopupMenuItem(
                                  value: 'delete', child: Text('Eliminar')),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  static String _subtitleFor(RegexRule r) {
    final streamBits = <String>[];
    if (r.streams.contains(RegexStream.userInput)) streamBits.add('Usuario');
    if (r.streams.contains(RegexStream.aiOutput)) streamBits.add('IA');
    final stageBits = <String>[];
    if (r.affectsDisplay) stageBits.add('pantalla');
    if (r.affectsPrompt) stageBits.add('instrucción');
    final flags = r.flags.isEmpty ? '' : '/${r.flags}';
    final pat = r.pattern.isEmpty ? '(vacío)' : '/${r.pattern}$flags';
    return '$pat  ·  ${streamBits.join("+")}  ·  ${stageBits.join("+")}';
  }

  void _openEditor(BuildContext context, RegexRule? existing) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => RegexRuleEditorScreen(existing: existing),
    ));
  }

  Future<void> _importStRegexFile(BuildContext context) async {
    final store = context.read<AppStore>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final bytes = result.files.first.bytes;
      if (bytes == null) {
        messenger.showSnackBar(
          const SnackBar(content: Text('No se pudo leer el archivo.')),
        );
        return;
      }
      dynamic root;
      try {
        root = jsonDecode(utf8.decode(bytes));
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text('JSON no válido: ${detalleErrorEsMx(e)}')));
        return;
      }
      final parsed = parseStRegexScripts(root);
      if (parsed.isEmpty) {
        messenger.showSnackBar(const SnackBar(
            content: Text(
                'No se encontraron reglas de SillyTavern en el archivo. Se esperaba un objeto, una lista de reglas o {regexScripts: […]}.')));
        return;
      }
      // 2026-07-03 review: skip equivalents (re-importing a file used to
      // stack duplicate rules that all ran) and surface rules the parser
      // imported DISABLED (ST-disabled or unsupported ST placements like
      // world-info/reasoning scripts).
      var added = 0;
      var skipped = 0;
      var disabledCount = 0;
      for (final r in parsed) {
        // 2026-07-13 (audit round 19, ReDoS): a catastrophic-backtracking
        // pattern arriving via import is KEPT but DISABLED — data
        // conservation over silent drops; enabling it is then a conscious
        // act (and the editor's own save probe will warn again). Counted in
        // the existing "imported disabled (review before enabling)" bucket.
        if (r.enabled && !await regexPatternIsSafe(r.pattern, r.flags)) {
          r.enabled = false;
        }
        if (store.addRegexRuleIfNew(r)) {
          added++;
          if (!r.enabled) disabledCount++;
        } else {
          skipped++;
        }
      }
      final parts = <String>[
        'Se importaron $added ${added == 1 ? "regla" : "reglas"}',
        if (skipped > 0) 'Se omitieron $skipped ${skipped == 1 ? "duplicado" : "duplicados"}',
        if (disabledCount > 0)
          '$disabledCount importadas desactivadas (revísalas antes de activarlas)',
      ];
      messenger.showSnackBar(SnackBar(content: Text('${parts.join(' · ')}.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Error al importar: ${detalleErrorEsMx(e)}')));
    }
  }
}

/// Full-screen editor for a single [RegexRule] plus a live TEST box.
class RegexRuleEditorScreen extends StatefulWidget {
  final RegexRule? existing;
  const RegexRuleEditorScreen({super.key, this.existing});

  @override
  State<RegexRuleEditorScreen> createState() => _RegexRuleEditorScreenState();
}

class _RegexRuleEditorScreenState extends State<RegexRuleEditorScreen> {
  late final TextEditingController _name;
  // "Find" accepts either a raw pattern OR a `/pat/flags` literal. We keep the
  // raw text the user typed and split it via parseRegexLiteral on save + in
  // the live preview.
  late final TextEditingController _find;
  late final TextEditingController _replace;
  late final TextEditingController _trim;
  late final TextEditingController _sample;

  bool _userInput = true;
  bool _aiOutput = true;
  bool _affectsDisplay = true;
  bool _affectsPrompt = true;
  bool _enabled = true;

  // Live-test stream selector.
  RegexStream _testStream = RegexStream.aiOutput;

  @override
  void initState() {
    super.initState();
    final r = widget.existing;
    _name = TextEditingController(text: r?.name ?? '');
    // Show the rule back as a `/pat/flags` literal when it has flags, else the
    // raw pattern.
    final findText = r == null
        ? ''
        : (r.flags.isEmpty ? r.pattern : '/${r.pattern}/${r.flags}');
    _find = TextEditingController(text: findText);
    _replace = TextEditingController(text: r?.replacement ?? '');
    _trim = TextEditingController(text: (r?.trimStrings ?? const []).join('\n'));
    _sample = TextEditingController(
        text: 'El veloz murciélago hindú comía feliz cardillo y kiwi.');
    _userInput = r?.streams.contains(RegexStream.userInput) ?? true;
    _aiOutput = r?.streams.contains(RegexStream.aiOutput) ?? true;
    _affectsDisplay = r?.affectsDisplay ?? true;
    _affectsPrompt = r?.affectsPrompt ?? true;
    _enabled = r?.enabled ?? true;
    // Listen so the live preview updates as the user types.
    for (final c in [_find, _replace, _trim, _sample]) {
      c.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _find.dispose();
    _replace.dispose();
    _trim.dispose();
    _sample.dispose();
    super.dispose();
  }

  void _onChanged() => setState(() {});

  /// 2026-07-03 review: inline validity feedback for the Find box. The
  /// APPLY engine deliberately no-ops an invalid pattern (never crash a
  /// render), which made a typo'd rule indistinguishable from "no match" —
  /// it failed silently forever. Empty box → no error (the save gate has
  /// its own message).
  String? _findErrorText() {
    final raw = _find.text;
    if (raw.trim().isEmpty) return null;
    final lit = parseRegexLiteral(raw);
    if (lit.pattern.isEmpty) return 'El patrón está vacío.';
    return regexPatternIsValid(lit.pattern, lit.flags)
        ? null
        : 'La expresión regular no es válida y nunca coincidiría.';
  }

  /// Build the in-progress rule from the current form fields (for preview /
  /// save). Always targets BOTH stages here so the live preview reflects the
  /// pattern regardless of the affects* toggles; the preview passes the chosen
  /// stage at call time.
  RegexRule _buildRuleForPreview() {
    final lit = parseRegexLiteral(_find.text);
    final trims = _trim.text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return RegexRule(
      name: _name.text,
      pattern: lit.pattern,
      flags: lit.flags,
      replacement: _replace.text,
      trimStrings: trims,
      streams: [
        if (_userInput) RegexStream.userInput,
        if (_aiOutput) RegexStream.aiOutput,
      ],
      // For the live preview we force BOTH stages true so the chosen-stage
      // call always sees the rule; the saved rule uses the real toggles.
      affectsDisplay: true,
      affectsPrompt: true,
      enabled: true,
    );
  }

  Future<void> _save() async {
    final lit = parseRegexLiteral(_find.text);
    final messenger = ScaffoldMessenger.of(context);
    // 2026-07-03 review: an empty pattern saves a dead rule and an invalid
    // one no-ops forever — stop at the door with a clear message instead.
    if (lit.pattern.isEmpty) {
      messenger.showSnackBar(const SnackBar(
          content:
              Text('Añade primero un patrón de búsqueda. Una regla vacía nunca se activa.')));
      return;
    }
    if (!regexPatternIsValid(lit.pattern, lit.flags)) {
      messenger.showSnackBar(const SnackBar(
          content: Text(
              'Corrige el patrón de búsqueda. La expresión regular no es válida y la regla no se activará.')));
      return;
    }
    // 2026-07-13 (audit round 19, ReDoS): probe the pattern in a killable
    // isolate before it can ever run against chat text — a catastrophic-
    // backtracking pattern would otherwise freeze the UI on every bubble /
    // prompt build with no way back but force-closing the app.
    if (!await regexPatternIsSafe(lit.pattern, lit.flags)) {
      messenger.showSnackBar(const SnackBar(
          content: Text(
              'Este patrón puede bloquear la aplicación por retroceso excesivo. Simplifícalo y evita cuantificadores anidados como (a+)+.')));
      return;
    }
    if (!mounted) return;
    final trims = _trim.text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final streams = <RegexStream>[
      if (_userInput) RegexStream.userInput,
      if (_aiOutput) RegexStream.aiOutput,
    ];
    if (streams.isEmpty) {
      // A rule with no stream would never fire — default to both rather than
      // silently saving a dead rule.
      streams
        ..add(RegexStream.userInput)
        ..add(RegexStream.aiOutput);
    }
    final store = context.read<AppStore>();
    final existing = widget.existing;
    if (existing == null) {
      store.addRegexRule(RegexRule(
        name: _name.text.trim().isEmpty ? 'Regla' : _name.text.trim(),
        pattern: lit.pattern,
        flags: lit.flags,
        replacement: _replace.text,
        trimStrings: trims,
        streams: streams,
        affectsDisplay: _affectsDisplay,
        affectsPrompt: _affectsPrompt,
        enabled: _enabled,
      ));
    } else {
      final edited = existing.clone()
        ..name = _name.text.trim().isEmpty ? 'Regla' : _name.text.trim()
        ..pattern = lit.pattern
        ..flags = lit.flags
        ..replacement = _replace.text
        ..trimStrings = trims
        ..streams = streams
        ..affectsDisplay = _affectsDisplay
        ..affectsPrompt = _affectsPrompt
        ..enabled = _enabled;
      store.updateRegexRule(edited);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final previewRule = _buildRuleForPreview();
    final preview = applyRegexRules(
      _sample.text,
      [previewRule],
      stream: _testStream,
      stage: RegexStage.display,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Nueva regla' : 'Editar regla'),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('Guardar'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Nombre',
              hintText: 'Por ejemplo, quitar acotaciones',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _find,
            decoration: InputDecoration(
              labelText: 'Buscar',
              helperText: 'Expresión regular. Admite /patrón/indicadores o un patrón directo. Indicadores: i (ignorar mayúsculas), g (reemplazar todo), m (multilínea), s (punto incluye saltos de línea).',
              helperMaxLines: 3,
              errorText: _findErrorText(),
            ),
            style: const TextStyle(fontFamily: 'monospace'),
            maxLines: null,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _replace,
            decoration: const InputDecoration(
              labelText: 'Reemplazar',
              helperText: 'Usa \$1..\$9 para grupos de captura y {{match}} para la coincidencia completa.',
              helperMaxLines: 2,
            ),
            style: const TextStyle(fontFamily: 'monospace'),
            maxLines: null,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _trim,
            decoration: const InputDecoration(
              labelText: 'Recortar cadenas (opcional)',
              helperText: 'Una cadena por línea. Se eliminan del texto coincidente donde se usa {{match}}.',
              helperMaxLines: 2,
            ),
            maxLines: null,
          ),
          const SizedBox(height: 18),
          Text('Se aplica a',
              style: TextStyle(
                  fontWeight: FontWeight.w600, color: EmberColors.textHigh)),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            value: _userInput,
            onChanged: (v) => setState(() => _userInput = v ?? false),
            title: const Text('Entrada del usuario (turnos del perfil)'),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            value: _aiOutput,
            onChanged: (v) => setState(() => _aiOutput = v ?? false),
            title: const Text('Salida de IA (turnos del personaje)'),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _affectsDisplay,
            onChanged: (v) => setState(() => _affectsDisplay = v),
            title: const Text('Aplicar al texto mostrado'),
            subtitle: const Text('Transforma la burbuja del chat sin modificar el almacenamiento.'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _affectsPrompt,
            onChanged: (v) => setState(() => _affectsPrompt = v),
            title: const Text('Aplicar al mensaje enviado al modelo'),
            subtitle:
                const Text('Transforma el historial enviado sin modificar el almacenamiento.'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _enabled,
            onChanged: (v) => setState(() => _enabled = v),
            title: const Text('Activado'),
          ),
          Divider(height: 32, color: EmberColors.stroke),
          // ── Live test box ─────────────────────────────────────────────
          Row(
            children: [
              Text('Probar',
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: EmberColors.textHigh)),
              const Spacer(),
              SegmentedButton<RegexStream>(
                segments: const [
                  ButtonSegment(
                      value: RegexStream.userInput, label: Text('Usuario')),
                  ButtonSegment(
                      value: RegexStream.aiOutput, label: Text('IA')),
                ],
                selected: {_testStream},
                onSelectionChanged: (s) =>
                    setState(() => _testStream = s.first),
                showSelectedIcon: false,
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _sample,
            decoration: const InputDecoration(
              labelText: 'Texto de muestra',
              border: OutlineInputBorder(),
            ),
            maxLines: null,
          ),
          const SizedBox(height: 10),
          Text('Resultado',
              style: TextStyle(color: EmberColors.textMid, fontSize: 12)),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: EmberColors.bgElevated,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: EmberColors.stroke),
            ),
            child: SelectableText(
              preview.isEmpty ? '(vacío)' : preview,
              style: TextStyle(color: EmberColors.textHigh),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'El resultado muestra la transformación del texto visible para el flujo elegido. Se aplica independientemente de las opciones anteriores.',
            style: TextStyle(color: EmberColors.textDim, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
