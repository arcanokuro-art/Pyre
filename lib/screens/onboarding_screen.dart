import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_store.dart';
import '../theme.dart';

/// First-run onboarding. Shown once when the user opens Pyre on a
/// fresh install with no provider configured.
///
/// Wave CY.18.39: collapsed from a 3-step flow (welcome → provider
/// picker → paste key) into a SINGLE welcome screen. The old picker
/// step felt forced and the paste-key step duplicated work that the
/// API Connections screen already handles better. New users now see
/// a single overview of what Pyre is + a "Get started" button that
/// drops them straight into the app.
///
/// A quiet implied-consent line sits under the Get started button —
/// no checkbox, no gate. Continuing accepts the Terms of Use and
/// Privacy Policy, which live in full under More -> About Pyre.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  bool _busy = false;

  void _getStarted() {
    if (_busy) return;
    setState(() => _busy = true);
    context.read<AppStore>().markOnboardingSeen();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: EmberColors.primary.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.local_fire_department,
                  color: EmberColors.primary,
                  size: 30,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Te damos la bienvenida a Pyre',
                style:
                    TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'Una interfaz privada para juegos de rol. Tú eliges el servicio de IA.',
                style: TextStyle(
                  color: EmberColors.textMid,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: ListView(
                  children: [
                    _bulletRow(
                      Icons.vpn_key_outlined,
                      'Usa tu propia clave',
                      'Pyre se conecta directamente con el proveedor de IA que elijas. '
                          'No hay un servidor intermediario.',
                    ),
                    _bulletRow(
                      Icons.shield_outlined,
                      'Tus datos permanecen en este dispositivo',
                      'Personajes, conversaciones y claves API se guardan localmente. '
                          'No tenemos un servidor que los reciba.',
                    ),
                    _bulletRow(
                      Icons.tune_outlined,
                      'Diseñado para juegos de rol',
                      'Importación de tarjetas de SillyTavern, conversaciones grupales, preajustes, '
                          'libros de conocimientos y ramas de conversación.',
                    ),
                    _bulletRow(
                      Icons.explore_outlined,
                      'Explora tarjetas',
                      'Explora botbooru.com desde la aplicación e importa '
                          'personajes con un toque.',
                    ),
                    _bulletRow(
                      Icons.auto_awesome,
                      'Herramientas avanzadas',
                      'Creador con IA para personajes, escenarios y '
                          'perfiles, puntos de control por rama, seguimiento '
                          'del estado con fichas dinámicas, guion narrativo y '
                          'fondos dinámicos según la escena.',
                    ),
                    _bulletRow(
                      Icons.check_circle_outline,
                      'Configura una sola vez',
                      'Añade un proveedor en Más → Conexiones API, elige o crea '
                          'una tarjeta y, si quieres, crea un perfil propio. '
                          'Pyre incluye instrucciones optimizadas para juegos de rol. '
                          'Puedes empezar sin ajustar opciones técnicas.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _busy ? null : _getStarted,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Comenzar',
                            style: TextStyle(fontSize: 15)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Al continuar, aceptas los términos de uso y la política de privacidad.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: EmberColors.textMid,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bulletRow(IconData icon, String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: EmberColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: TextStyle(
                    color: EmberColors.textMid,
                    fontSize: 12,
                    height: 1.45,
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
