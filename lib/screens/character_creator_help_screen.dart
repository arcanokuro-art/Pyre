import 'package:flutter/material.dart';

import '../theme.dart';

/// Practical tips for using the AI Character Creator, shown by the "?"
/// icon inside the Creator itself. Kept short and actionable — the full
/// conceptual walkthrough (phases, building modes, how the build runs)
/// lives in More → Character Creator → "How the Character Creator works".
class CharacterCreatorHelpScreen extends StatelessWidget {
  const CharacterCreatorHelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Consejos del creador')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          _h1('Consejos del creador'),
          _p('Guía breve para crear fichas. Para conocer las fases, los modos y los ajustes, abre Más → Ajustes del creador → Cómo funciona el creador de personajes.'),

          _h2('Botón para adjuntar'),
          _p('El botón + antes del campo de texto abre tres opciones para adjuntar.'),
          _bullet('🖼 Imagen · elige una referencia. El modelo de visión describe al personaje y el asistente usa esa descripción como contexto. Configura un proveedor con visión en Más → Conexiones API.'),
          _bullet('📛 Tarjeta de personaje · elige un PNG o JSON chara_card_v2. Los metadatos se incorporan al chat para editar la tarjeta o usarla como referencia.'),
          _bullet('📄 Documento · elige un TXT, MD o PDF. Se incorpora todo el texto. Los PDF escaneados requieren reconocimiento de texto, que aún no está disponible.'),

          _h2('Consejos útiles'),
          _bullet('Empieza con una idea general. «Princesa rota, fría por fuera y sensible por dentro» ofrece más contexto que una lista de datos.'),
          _bullet('Si tienes una imagen de referencia, adjúntala primero. Su descripción servirá de contexto en las preguntas posteriores.'),
          _bullet('Al pedir cambios, sé específico. «Cambia su edad a 22» ofrece más precisión que «hazla mayor».'),
          _bullet('Si el asistente evita ciertas solicitudes, revisa las limitaciones del proveedor y el modelo elegido.'),
          _bullet('Indica a la IA cuándo crear la ficha o escribe /build. La ficha completa se genera en varias pasadas.'),
          _bullet('La ficha permanece vacía mientras conversan y se completa al crearla. Revisa los campos antes de guardar.'),

          _h2('Acerca de los modelos'),
          _p('La calidad y las restricciones de las respuestas dependen del modelo. Los modelos comerciales pueden rechazar ciertas solicitudes de contenido adulto. Elige el proveedor que prefieras y ten en cuenta el consumo de tokens.'),

          _h2('Solución de problemas'),
          _bullet('«No hay proveedor configurado» · abre Más → Conexiones API y añade un proveedor.'),
          _bullet('«Falló el análisis de imagen» · configura un proveedor compatible con visión en Más → Conexiones API.'),
          _bullet('Si la creación falla o quedan campos vacíos, el creador intenta completarlos. Escribe /build para reintentar o elige otro modelo.'),
          _bullet('Si una edición pequeña cambia toda la tarjeta, el modelo pudo ignorar la instrucción de conservar los campos. Prueba un modelo que siga mejor las instrucciones.'),
          _bullet('La generación puede tardar si la tarjeta es extensa. Aumenta el máximo de tokens en Más → Ajustes del creador → Ajustes de generación.'),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  static Widget _h1(String text) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      );

  static Widget _h2(String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 6),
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

  static Widget _p(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: TextStyle(
            color: EmberColors.textHigh,
            fontSize: 13,
            height: 1.5,
          ),
        ),
      );

  static Widget _bullet(String text) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(right: 8, top: 6),
              child: Icon(Icons.circle, size: 4, color: EmberColors.textMid),
            ),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: EmberColors.textHigh,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      );
}
