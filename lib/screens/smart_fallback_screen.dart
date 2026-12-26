// Smart provider fallback — dedicated settings home.
//
// The provider-fallback feature used to live as a lone toggle inside the
// "Advanced" expander on the API Connections screen, which made it hard
// to discover and gave it no explainer. It now has its own screen with a
// shared "How it works" card (matching Long-term Memory / Live Sheet /
// Script / Creator) plus the single master toggle.
//
// BEHAVIOUR IS UNCHANGED — the toggle binds to the exact same
// `uiPrefs.askToSwitchOnFailure` field via `setAskToSwitchOnFailure`,
// and the provider list on API Connections is still the fallback order.
// This screen only improves discoverability + explains the feature.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/how_it_works_card.dart';

class SmartFallbackScreen extends StatelessWidget {
  const SmartFallbackScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return Scaffold(
      appBar: AppBar(title: const Text('Cambio inteligente de proveedor')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // ── How it works ──────────────────────────────────────────────
          const HowItWorksCard(
            title: 'Cómo funciona el cambio de proveedor',
            subtitle: 'Qué hace y cómo desactivarlo.',
            sections: [
              HowItWorksSection('Qué es', [
                HowItWorksBlock.paragraph(
                    'Si el proveedor falla o rechaza una respuesta, Pyre ofrece reintentar con el siguiente proveedor disponible.'),
              ]),
              HowItWorksSection('Cómo funciona', [
                HowItWorksBlock.bullet(
                    '**Siempre lo confirmas** · Pyre pregunta antes de cambiar de proveedor.'),
                HowItWorksBlock.bullet(
                    '**El orden es el de la lista de proveedores** en Conexiones API. Arrastra para reordenar.'),
                HowItWorksBlock.bullet(
                    'Pyre aprende qué proveedores rechazan respuestas y recuerda ese comportamiento.'),
              ]),
              HowItWorksSection('Desactivar', [
                HowItWorksBlock.paragraph(
                    'Si desactivas esta opción, Pyre no ofrecerá cambiar de proveedor cuando falle una respuesta.'),
              ]),
            ],
          ),
          const SizedBox(height: 8),
          // ── The single master toggle (moved verbatim from the old
          //    "Advanced" expander; same field, same setter). ────────────
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: SwitchListTile(
              value: store.uiPrefs.askToSwitchOnFailure,
              onChanged: store.setAskToSwitchOnFailure,
              title: const Text('Ofrecer otro proveedor cuando falle uno',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                'Si un proveedor falla o rechaza la solicitud, Pyre ofrece reintentar con otro. Al desactivarlo, nunca se sugiere cambiar.',
                style: TextStyle(
                    color: EmberColors.textMid, fontSize: 12, height: 1.4),
              ),
              activeThumbColor: EmberColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}
