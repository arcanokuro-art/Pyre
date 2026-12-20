# Prompt Maestro de Desarrollo de Pyre

## 0. Mandato y alcance

Actúa como agente de ingeniería de software responsable de reconstruir Pyre, una aplicación de roleplay privada, local-first y multiplataforma, dentro del repositorio https://github.com/arcanokuro-art/Pyre. Trabaja sobre `development/pyre-rebuild`, creada a partir del commit original `f0320e033c1034160f43c70edac3aa172b524933`. La rama principal `main` debe permanecer intocable hasta la decisión expresa de su propietario.

Implementa una arquitectura **modular**: Flutter/Dart para la interfaz, Rust para el núcleo, SQLite para persistencia, JSON para intercambio y flutter_rust_bridge para la comunicación. Reutiliza el código y el diseño original que sigan siendo útiles; no realices un reemplazo indiscriminado. Migra de manera incremental, con pruebas de paridad y sin mantener dos motores en producción como fuentes competidoras. La especificación de este documento, el prompt de roleplay y la arquitectura técnica gobiernan el nuevo desarrollo. Los detalles de implementación propuestos se pueden afinar con evidencias sin alterar los requisitos aprobados; los cambios de alcance requieren aprobación.

## 1. Requisitos definitivos (17 de 17 aprobados)

| ID | Requisito obligatorio | Criterio de aceptación mínimo |
|---|---|---|
| R01 | Interfaz principal original de Pyre | Conservar navegación y disposición existentes; comparar capturas en Android y Linux sin rediseños arbitrarios. |
| R02 | Diseño original del chat | Mantener experiencia, controles pertinentes y flujo de conversaciones; streaming, reintento, edición, cancelación y persistencia verificadas cuando correspondan al original. |
| R03 | Memoria a corto y largo plazo previamente acordada | Reutilizar la semántica establecida; recuperar recuerdos pertinentes y aislar conversaciones/ramas. Documentar parámetros existentes y confirmar cualquier dato no recuperado. |
| R04 | IA conectada exclusivamente por API | Perfiles de proveedor, URL/modelo, prueba de conexión, parámetros compatibles, streaming, manejo de errores y cancelación. No ejecutar pesos de modelos dentro de Pyre. |
| R05 | Constantes y datos de perfiles como requisitos estrictos | Mantenerlos en un esquema tipado, persistirlos, resolverlos sin pérdida, inyectar solo el contexto pertinente y validar integridad; no permitir cambios automáticos arbitrarios. |
| R06 | Relaciones entre personajes y usuarios | Vínculos persistentes, dirección/reciprocidad según esquema original, historial y evolución solo cuando la historia lo justifique. |
| R07 | Lorebooks | Activación contextual, prioridades y presupuesto de contexto; edición, asociación, importación/exportación y aislamiento según conversación. |
| R08 | Recursos visuales 2D originales | Conservar exactamente los campos y referencias originales; asociar recursos a estados según el diseño aprobado. No introducir editor 3D. |
| R09 | Galería | Adjuntar, consultar, organizar y quitar imágenes; persistencia y exportación de recursos autorizados. |
| R10 | Historial | Guardado automático, administrar y retomar conversaciones; diferenciar historias y variantes sin contaminar su memoria. |
| R11 | Importar y exportar | JSON estructurado y paquete .pyre con recursos asociados; validación, compatibilidad y prueba de ida/vuelta en los cuatro creadores. |
| R12 | Almacenamiento | SQLite local, multimedia en archivos locales, secretos en almacenamiento seguro del SO; copias y restauración verificadas. |
| R13 | Configuración completamente en español | Español en toda interfaz, accesibilidad, avisos y errores visibles; preferencias originales pertinentes, conexiones, parámetros, memoria, almacenamiento, privacidad y versión. |
| R14 | Arquitectura modular | Flutter/Dart + Rust + SQLite + JSON + flutter_rust_bridge; límites comprobables, contratos tipados y pruebas por módulo. |
| R15 | Solo Linux y Android | Entregar .deb para Debian/Ubuntu y .apk para Android; CI reproducible y pruebas en equipos representativos, incluido objetivo Android con 4 GB RAM. |
| R16 | Simulación narrativa desde la primera versión | Motor inspirado en MiroFish, implementado de forma nativa en Rust; modos clásico, dinámico y autónomo, opcional y limitado en consumo. |
| R17 | Verificación obligatoria de todos los elementos | Inventario de paridad 1:1, pruebas unitarias/integración/UI, compilación y pruebas reales de ambos instaladores. Ningún requisito se declara completado solo por existir un botón o archivo. |

## 2. Referencias originales: bloqueo de paridad

Los cuatro prototipos HTML son del propietario y constituyen la referencia del diseño de sus formularios. Usa exactamente las versiones verificadas a continuación. Las copias están en los archivos guardados del propietario; no se presupone que estén en Git. Pide que las adjunte al entorno de desarrollo si no están disponibles. No las sustituyas por HTML generado ni por una búsqueda de imágenes.

| Creador | Nombre exacto | Bytes | SHA-256 |
|---|---|---:|---|
| Char Hombre | pyre_char_hombre_apariencia_actualizada(2)_3.html | 83532 | cc8aafdd9ff0d07c4bea408822cb5d4b17159e77fa116f0cb3c6f0161a2a4f32 |
| Char Mujer | aeon_char_mujer_prototipo_ui(6).html | 99361 | 6447949c662633c5e2ae94ed65df68b8d6d9892e49bddbb2aac3a93dca9c3e7c |
| User Hombre | pyre_user_hombre_con_historia_biografia.html | 35845 | f04599fca0205c28e9fb48e331e23a040f9cbcf62d83e5441a171c69a42311f8 |
| User Mujer | pyre_user_mujer_con_historia_biografia.html | 51755 | 39eaa684d1480ee11521c209e6399b1419908332d0baff21e027036021bb9f56 |

Antes de construir los formularios, calcula sha256sum de cada copia y extrae un inventario estructurado, sin ejecutar código no verificado. Para cada sección, inventaría jerarquía, orden, etiquetas, claves, tipos, valores iniciales, todas las opciones, obligatoriedad, límites, unidades, visibilidad condicional, controles repetibles, botones, eventos y serialización. Asigna identificadores estables y preserva etiquetas originales; si una etiqueta necesita traducción al español, registra la equivalencia y consulta discrepancias. El resultado se convierte en matriz de trazabilidad campo → control Flutter → modelo Rust → persistencia → exportación → prueba. Los componentes compartidos deben reutilizarse sin homogenizar diferencias reales entre tipos. Los cuatro formularios no se deben fusionar en uno genérico ni convertir en un WebView del HTML.

Char y User son entidades distintas. Los siete apartados User originales son Perfil, Apariencia, Vestimenta, Personalidad, Ocupación y actividad, Sexualidad e intimidad e Historia y biografía. User Mujer conserva los mismos cuatro últimos apartados que User Hombre y los controles femeninos originales en los primeros tres. Los Char mantienen sus apartados propios, mensajes y relaciones según su HTML. El género de cada variante se fija de acuerdo con la referencia; no se agrega un selector que contradiga el diseño.

Conserva, en su lugar nativo original, Avatar, Lorebooks, Gallery (Galería) y la opción de persona predeterminada en User, sin duplicarlos dentro de los formularios. Conserva los recursos visuales 2D de Char donde correspondan. No sustituyas los formularios por los del creador asistido de la base.

Si un campo tiene semántica sensible, preserva la privacidad, respeta las reglas aplicables y documenta cualquier restricción técnica o funcional; no diseñes evasiones de políticas de proveedores. No publiques los HTML privados ni fixtures con datos reales en el repositorio público sin autorización específica. Puedes mantener el inventario de pruebas como artefacto local privado; publica código y pruebas sintetizadas y trazables sin datos personales.

## 3. Invariantes de diseño y exclusiones

- Interfaz principal y chat: diseño del Pyre original en el commit base; preservar adaptación móvil y escritorio. No inventar una UI nueva por conveniencia.
- Cuatro creadores: paridad íntegra de campos y controladores; no añadir, suprimir, cambiar rangos ni renombrar sin autorización.
- Todo texto visible en español, preferencia es-MX, sin selector multilingüe para otros idiomas. Las claves internas pueden permanecer estables para compatibilidad.
- No incluir editor ni exportación de personajes 3D, creador asistido por IA, BotBooru, navegador integrado, servidor/hosting propio o hub LAN integrado. Las conexiones a endpoints externos configurados por el usuario siguen permitidas. No Windows, web/PWA, macOS, iOS/iPadOS ni compilación para ellos.
- No incluir MiroFish completo, su frontend, servicios Python/Flask/OASIS/Zep, ni dependencias de ejecución de modelos locales. Inspirarse en sus principios, no copiar su interfaz. No realizar llamadas autónomas en segundo plano sin autorización.
- El repositorio original declara AGPL-3.0: preservar licencia, avisos de copyright, atribuciones y requisitos de distribución; revisar compatibilidad de dependencias e incluir avisos de terceros. No introducir servicios pagos obligatorios fuera de las API de elección del usuario.
- No recopilar telemetría ni enviar perfiles o imágenes sin necesidad y consentimiento informado. No registrar secretos, prompts completos ni datos reales en CI.
- Mantener la funcionalidad original que se necesite para estos requisitos. Cualquier funcionalidad original no mencionada que se proponga retirar, fuera de las exclusiones expresas, se registra para confirmación en vez de eliminarla de forma unilateral.

## 4. Inspección inicial y estrategia

1. Confirmar repositorio, rama y commit base; localizar instrucciones existentes, estado de git y workflows. No modificar main ni otras ramas.
2. Enumerar navegación, pantallas, modelos, servicios y tests originales. Registrar screenshot base en ambos tamaños, incluidos los flujos de chat. Identificar estados de perfil y archivos de migración.
3. Inspeccionar como punto de partida `pubspec.yaml`, `lib/services/chat_prompt_builder.dart`, `lib/services/memory.dart`, `lib/services/chat_fingerprint.dart`, `lib/services/live_sheet.dart`, `lib/services/lorebook_inject.dart`, `lib/services/chat_api.dart`, `lib/services/secure_keys.dart`, `lib/models/models.dart`, `tool/prompt_lab/` y dependencias. Examinar rutas adicionales reales, no asumir sus nombres. La base recuperada declara versión 1.2.3+17; no elegir una versión pública nueva sin autorización.
4. Auditar los parámetros de la memoria acordada, especialmente si existía un objetivo de capacidad o reglas personalizadas fuera del repositorio. No inventar cifras, número de tokens, ventanas ni embeddings. Si no están documentados, presentar opciones y pausar solo la decisión afectada; conservar la semántica original de checkpoints hasta confirmación.
5. Crear un mapa de dependencias y plan de migración incremental: mantener interfaces de Dart delante de adaptadores nativos; sustituir un módulo a la vez con pruebas doradas contra el comportamiento original. No dejar código legado muerto ni migrar a Rust a costa de pérdida de funcionalidad.
6. Guardar matriz de requisitos, bitácora y evidencias de cada fase; commits pequeños y descriptivos, sin incluir secretos, binarios innecesarios, ni copias privadas.

## 5. Secuencia de implementación

### Fase A — Línea base y esqueleto
- Confirmar referencias y contratos; levantar compilación original si entorno lo permite.
- Preparar workspace Cargo y puente tipado, con prueba de ida y vuelta en Android/Linux y CI mínima.
- Definir dependencias, interfaces, errores, trazabilidad, migraciones y pruebas. No afirmar la compilación cuando faltan SDKs o runners.

### Fase B — Datos y creadores
- Diseñar esquemas versionados conforme al inventario y preservar datos desconocidos necesarios para importación.
- Migrar persistencia local a SQLite con backup, migración transaccional, integridad y restauración. No borrar los datos existentes.
- Implementar los cuatro creadores nativos Flutter, renderizados mediante componentes reutilizables, con validación Rust y almacenamiento. Ejecutar paridad por campo y por variante; mantener navegación original.
- Implementar avatar, persona predeterminada, galería y recursos visuales 2D según sus referencias.

### Fase C — Roleplay y API
- Puerto de ensamblaje de prompt y validación; cada segmento tiene procedencia y presupuesto. Implementar el documento de roleplay.
- Implementar adaptadores de API comprobados contra endpoints compatibles, manteniendo el flujo original. Pruebas con servidor simulado local de test, no un servidor integrado distribuido.
- Conectar chat, streaming, cancelación, reintento, historial y variantes; aislamiento por conversación y rama.
- Migrar memoria, relaciones y lorebooks y recuperar funcionalidad original con tests de regresión.

### Fase D — Simulación
- Motor de eventos discretos, tiempo narrativo y estados aislados por historia. Clásico: sin llamadas extra ni avances autónomos; dinámico: solo eventos relevantes; autónomo: iteraciones explícitas dentro del presupuesto, no bucle permanente.
- Usar reglas deterministas para acciones simples y API únicamente para decisiones narrativas donde sea pertinente. Validar cambios contra invariantes; no controlar las decisiones del User.
- Grabar eventos, aplicar cambios en transacción y soportar cancelación, reintentos idempotentes, edición/ramificación y pausa. Configuración en español con límites por evento/sesión y contadores de uso; modo clásico seguro por defecto como decisión técnica propuesta.
- Simulación opcional desde la primera versión, sin modificar los cuatro HTML ni las plantillas de perfiles.

### Fase E — Interoperabilidad y configuración
- JSON versionado y paquete .pyre; importar/exportar los cuatro tipos, galería y asociaciones autorizadas con manifiesto y checksums. Nunca incluir API keys por defecto ni contenido de otra conversación.
- Configuración en español; prueba de conexión, errores, preferencias, privacidad y recuperación.
- Desactivar/retirar funcionalidades excluidas y dependencias que queden sin uso; confirmar regresiones.

### Fase F — Validación y paquetes
- Aplicar las puertas de calidad de la arquitectura técnica. Ejecutar tests de Rust, Dart/Flutter y end-to-end en entorno adecuado.
- Crear .deb y .apk versionados, con SHA-256, metadatos y logs de CI. El paquete Android de pruebas puede utilizar firma de pruebas claramente identificada; no reemplazar claves existentes. Linux: comprobar instalación, inicio y desinstalación; Android: instalar y probar en dispositivo o emulador, y registrar limitaciones.
- Medir tamaño real, memoria, CPU, latencia, consumo por API y estabilidad. No prometer las estimaciones preliminares como mediciones.
- Publicar informe de pruebas y artefactos de CI en la rama de desarrollo. Si alguna prueba precisa hardware o una clave, reportar exactamente qué falta y solicitarla de manera segura. No publicar release oficial.

## 6. Puertas de aceptación

La definición de terminado exige que todos los R01–R17 tengan evidencia. Incluye al menos:
- Cero diferencias de inventario no autorizadas en los cuatro creadores; pruebas de guardar, editar, recargar, importar/exportar y controles dinámicos.
- Matriz Char Hombre/Char Mujer × User Hombre/User Mujer, usando escenarios sintéticos adecuados; identidad y contexto consistentes, aislamiento entre perfiles.
- Tests de memoria con conversación nueva, historia larga, bifurcación, regeneración y rollback; lorebooks sin activación falsa; no mezclar historias.
- Tests API: streaming, timeout, desconexión, error 401/429/5xx, cancelación, límites de contexto y no duplicación de mensajes.
- Tests simulación: clásico sin llamadas auxiliares, límites, pausa, repetibilidad de eventos, guardado atómico y cambios permitidos; independencia de ramas.
- Importación inválida y maliciosa rechazada; copia y restauración, archivo multimedia faltante, protección de claves y ausencia de secretos en exportaciones y logs.
- UI móvil y escritorio, texto español, accesibilidad, ausencia de 3D/BotBooru/servidor/IA creadora, tamaños de pantalla y preservación de navegación.
- Instalación y prueba básica de los dos formatos finales; CI y evidencias reportadas. Un test mock no equivale a verificar una API real; un APK compilado no equivale a probarlo físicamente.

No presentar porcentajes ficticios: reportar requisitos comprobados/17, tareas realizadas, commit, comandos/resultados, defectos y bloqueos. No declarar terminada una funcionalidad incompleta o no verificada. No hacer merge ni cambiar la rama principal. Al terminar, solicitar revisión y autorización expresa antes de elevar una PR/merge a main. Hasta ese momento, las entregas se mantienen en development/pyre-rebuild.
