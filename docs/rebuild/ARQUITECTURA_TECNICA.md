# Arquitectura técnica modular de Pyre

Estado: especificación inicial aprobada en alcance. Los nombres de crates y contratos son una propuesta técnica de implementación, adaptable tras inspección de la base sin cambiar requisitos. No hay código Rust nuevo ni compilaciones validadas en esta etapa de planificación.

## 1. Principios

Aplicación local-first, únicamente Android (.apk) y Linux Debian/Ubuntu (.deb), UI original en español. Flutter dibuja y presenta, Rust orquesta lógica de dominio, SQLite almacena. No servidor propio, WebView del creador, modelo local pesado ni proceso MiroFish. Adaptadores de API externos configurables. Servicios de plataforma (selector de archivos, permisos, bóveda) se conectan por interfaces. Preservar licencia AGPL-3.0 del repositorio base.

Arquitectura por capas con puertos/adaptadores:
```mermaid
flowchart TD
  UI[Flutter: pantallas originales y creadores] --> B[Puente tipado Flutter Rust]
  B --> A[Casos de uso y orquestación Rust]
  A --> D[Dominio: perfiles, constantes, historias]
  A --> P[Ensamblaje de prompts]
  A --> M[Memoria, lorebooks, relaciones]
  A --> S[Simulación de mundos]
  A --> E[Importación y exportación]
  P --> D
  M --> D
  S --> D
  A --> I[Puertos de infraestructura]
  I --> DB[(SQLite y multimedia local)]
  I --> API[Adaptadores HTTP/SSE de IA]
  I --> K[Almacén seguro del SO]
```

Dependencias hacia el interior: dominio no importa Flutter, bases de datos, red ni reloj del sistema; servicios usan contratos tipados; adaptadores implementan puertos. Ningún módulo llama a widgets ni muta almacenamiento de otro directamente. Usar inyección de dependencias, reloj y generadores de ID sustituibles, transacciones y eventos de dominio. Mantener un único dueño de cada dato.

## 2. Organización propuesta

Mantener el paquete Flutter existente en la raíz para reutilizar su UI y herramientas; introducir `rust/` como workspace. Evitar cambios de ubicación masivos hasta auditar la base.

```text
lib/
  app/                 # shell, navegación original, tema y localización
  features/
    library/           # listado y selección de perfiles
    creators/          # componentes compartidos y 4 formularios separados
    chat/              # chat original, streaming, variantes e historial
    lorebooks/
    memory/
    relationships/
    gallery/
    visual_resources/
    simulation/        # controles de modos y estado narrativo
    settings/
    transfer/          # importación/exportación y copias
  core/
    bridge/            # bindings generados y adaptador de casos de uso
    platform/          # almacen seguro, permisos y archivos
    presentation/      # estados async, errores españoles, componentes comunes
rust/
  Cargo.toml
  crates/
    pyre_domain/       # entidades, valores, invariantes, transiciones
    pyre_application/  # casos de uso, coordinación, puertos
    pyre_prompt/       # planificación y ensamblaje puro de contexto
    pyre_memory/       # checkpoints, huellas, recuperación
    pyre_lore/         # coincidencias contextuales y prioridades
    pyre_simulation/   # eventos, reloj narrativo, presupuestos
    pyre_storage/      # SQLite, transacciones, migraciones, media
    pyre_api/          # adaptadores HTTP/SSE, capacidades y errores
    pyre_transfer/     # JSON/.pyre, manifiestos, validación
    pyre_bridge/       # superficie flutter_rust_bridge
test/                  # Dart y Flutter
integration_test/      # flujos reales Linux/Android
docs/rebuild/          # especificaciones y evidencias
.github/workflows/     # validación y compilación de desarrollo
```

`creators/` incluye vistas independientes para Char Hombre, Char Mujer, User Hombre y User Mujer, más controles compartidos parametrizados por sus esquemas. El inventario manda: no construir una UI genérica que omita diferencias. Si la base usa otros nombres/ubicaciones, documentar el mapeo y transicionar gradualmente. No crear todos los crates vacíos solo para aparentar avance; dividir si tienen responsabilidad y contratos verificables.

## 3. Responsabilidades y contratos

| Módulo | Entradas/salidas y responsabilidades |
|---|---|
| domain | ProfileId, ProfileKind, ProfileRevision, Relation, Constant, NarrativeState, StoryId/BranchId, Message, Event; valida invariantes puras y transiciones. |
| application | CRUD y casos de uso, edición y creación de perfiles, apertura de conversación, envío/cancelación, iteración de simulación, importación/exportación; coordina transacciones y errores. |
| prompt | PromptInput → PromptPlan con segmentos tipados, presupuesto, roles y procedencia. No ejecuta HTTP directamente. |
| memory | Mensajes/anclas → checkpoints válidos; recuperación por historia/rama, política confirmada y pruebas de huellas. |
| lore | Contexto + entradas autorizadas → entradas activadas/ordenadas y motivos; sin instrucción privilegiada desde datos importados. |
| simulation | Snapshot + trigger + presupuesto + reloj → propuestas y eventos validados; determinismo de reglas y estado inmutable antes del commit. |
| storage | Repositorios y unidad de trabajo: SQLite, migraciones versionadas, archivos locales y recuperación; almacenamiento seguro separado. |
| api | ProviderConfig + PromptPlan + cancelación → stream de resultados y uso; adaptadores que reflejan diferencias de modelo/proveedor. |
| transfer | Bundle/JSON → manifest validado + plan de importación; confirma conflictos; exporta en archivos autorizados. |
| bridge | DTOs y resultados serializables, streams, cancelación, progreso; traduce errores técnicos a códigos para UI, no acopla datos a widgets. |

Ejemplos de operaciones de aplicación: `save_profile(draft, expected_revision)`, `load_profile(id)`, `start_chat(profile_ids, persona_id)`, `send_message(chat_id, branch_id, turn_id, text)`, `cancel_generation(turn_id)`, `advance_world(chat_id, branch_id, trigger, budget)`, `export_profile(id, format, selection)`, `preview_import(file)`, `commit_import(plan_id)`. Definir contratos definitivos conforme a modelos originales. Resultados tipados incluyen errores de validación por clave, conflicto de revisión, IO, API, cancelación y presupuesto. Evitar pasar SQL, tokens de acceso o rutas no validadas a widgets.

Flutter: usa estados de carga, vacío, éxito, error, cancelación; preserva navegación original. Evita bloquear UI durante llamadas, archivos o SQLite. Rust: operaciones async de red, trabajo pesado fuera del hilo de UI; escritura SQLite coordinada por transacciones y acceso concurrencia controlado. No crear runtimes duplicados ni hilos permanentes por personaje.

## 4. Esquema de almacenamiento propuesto

Tablas (nombre final flexible) con IDs estables, índices, claves foráneas, timestamps técnicos separados del tiempo narrativo y versión de esquema:
- profiles (id, tipo, revisión, nombre, género fijo según referencia, campos JSON tipados conforme a versión y referencias de media) y profile_revisions.
- profile_constants (vinculación a perfil/revisión, clave, valor tipado, ámbito y fuente); perfiles User/Char no se mezclan.
- chats, branches, messages, message_variants (parent_id, orden, variante seleccionada, actor y contenido); aislamiento e índices por historia/rama.
- memory_checkpoints (ancla, huella, procedencia y versión), memory_facts cuando corresponda a la política confirmada.
- relations, relation_events (alcance perfil o historia según modelo original, actor/objetivo, estado, evidencia).
- lorebooks, lore_entries, lorebook_links (prioridades, activadores, asociaciones originales).
- media_assets (hash, tipo MIME verificado, tamaño, ruta relativa, propietario lógico), gallery_items, visual_resources.
- narrative_snapshots, narrative_events, simulation_settings (modo, revisión, tiempo narrativo, presupuesto), sin duplicar perfil.
- provider_configs (metadatos no secretos, endpoint/modelo, capacidades), settings, schema_migrations. Las claves no van en SQLite ni en el paquete.

JSON en SQLite permite fidelidad de campos, no reemplaza validación Rust. Usar índices para relaciones, consultas de cronología y recuperación. Elegir driver SQLite compatible con ambas plataformas y licencias tras prueba; evaluar SQLite WAL con backup/consistencia, activar claves foráneas, migraciones forward-only o rollback seguro, staging. Hacer backup antes de migrar datos originales; validar recuentos, hashes, campos desconocidos y asociaciones; no borrar el origen hasta restauración probada.

Media bajo espacio privado persistente, rutas relativas controladas y nombres internos derivados de IDs/hashes; archivos temporales separados y limpieza, tamaños y límites configurables. No cargar galerías enteras en RAM: thumbnails y carga perezosa. Android: sandbox/SAF; Linux: rutas XDG apropiadas y permisos. Si falta el servicio de secretos Linux/Android, informar y pedir clave nuevamente; no guardar en claro. La biblioteca local no es cifrado total por defecto: comunicar protección y limitaciones.

## 5. API y roleplay

Conservar comportamiento compatible de los proveedores originales pertinentes; base verificada usa OpenAI-compatible y describe Anthropic nativo. Inspeccionar adaptadores reales y pruebas antes de fijar lista, no eliminar proveedores válidos salvo exclusiones de infraestructura. Implementar capacidad por proveedor/modelo (roles, streaming, visión si se usa recurso autorizado, límites, parámetros). URL personalizada validada, HTTPS y comprobación explícita de excepciones locales; proteger secretos ante redirecciones a otro host. Timeouts, cancelación, backoff acotado, errores 401/429/5xx, deduplicación de turno e indicadores de consumo. Nunca reenviar automáticamente una petición con resultado incierto como si fuera nueva; reintento controlado.

Flujo de envío:
1. UI solicita caso de uso con ID idempotente; almacenar turno inicial y snapshot de revisión.
2. Resolver perfiles y constantes autorizados, estado válido, memoria, lorebooks y mensajes de rama.
3. Ensamblar PromptPlan con presupuesto y adaptador de API. Validación de capacidad y datos antes de enviar.
4. Stream incremental de resultados; preservar borradores y estado de error/cancelación sin convertir texto parcial en hechos.
5. Confirmar respuesta y cambios aceptados en unidad de trabajo; actualizar recuerdos según política; mostrar respuesta y uso real.
6. Disparar simulación solo si modo habilitado, tiempo/acción autorizado y presupuesto disponible; nunca bloquear el chat esperando agentes irrelevantes.

Separar ejecutor de API del generador de eventos. Una respuesta auxiliar no es directamente un cambio en base de datos. Ver Prompt Maestro de Roleplay para el contrato narrativo.

## 6. Simulación multiagente ligera

Implementación propia de eventos discretos y grafo de relaciones lógico sobre tablas Rust/SQLite. No necesita grafo externo, Python, Flask, OASIS o Zep. Un scheduler inicia iteraciones solo durante actividad autorizada; sin proceso de fondo permanente. Cada personaje simulado tiene estado, conocimiento parcial, actividad y relaciones; se consultan datos relevantes, no se duplican perfiles.

- Clásico: ninguna iteración auxiliar.
- Dinámico: eventos en respuesta a avances o desencadenantes pertinentes.
- Autónomo: avance explícito por turnos/pasos dentro de un rango temporal y presupuesto.
- Evaluar acciones simples con reglas; agrupar consultas complejas cuando sea posible y evitar una llamada por personaje innecesaria.
- Validar propuestas por revisión, actor, estado, evidencia, cronología, transiciones y permisos. Persistir eventos aceptados de forma atómica y permitir rollback de historia por rama.
- Presupuestos: máximos configurables de llamadas, tokens estimados, pasos y concurrencia por sesión. Límite conservador por defecto se define tras pruebas y se enseña al usuario, sin inventar un objetivo de tokens previamente acordado. Respetar pausa/cancelación y no ejecutar si se agota presupuesto.
- El mundo no avanza en tiempo real por estar cerrada la app; el tiempo narrativo es explícito.
- Pruebas de cronología, conocimiento parcial, retención, eventos simultáneos, idempotencia y estados terminales. Medir impacto con 1/5/10 personajes como escenarios de prueba, no como límite de producto.

## 7. Importación/exportación y seguridad

JSON versionado, UTF-8, datos de perfil estructurados y compatibilidad con formatos originales pertinentes. .pyre como contenedor ZIP con extensión propia, manifiesto.json (versión de formato, tipo, IDs, referencias y checksums), documentos JSON y multimedia opcional. No incluir secretos; exportar solo asociaciones y recursos autorizados. Evitar exportar conversaciones completas en una tarjeta salvo selección explícita. Compatibilidad con versión anterior mediante migradores; si versión futura desconocida, no sobrescribir.

Importador: previsualización, límites de tamaño/cantidad, paths seguros sin traversal ni enlaces, verificación MIME/sha256, esquema y IDs, staging y transacción; conflictos de ID se resuelven con decisión visible (duplicar o reemplazar autorizado). No ejecutar scripts importados. Política de privacidad: archivos permanecen locales salvo exportación deliberada o envío necesario a la API configurada; mostrar que datos relevantes pueden salir al proveedor. Logs redaccionados, fixtures sintéticos, sin claves en GitHub ni CI, no enviar imágenes a modelos sin capacidad/autorización.

## 8. Rendimiento y plataformas

Las cifras previas (aprox. 35–90 MB Android y 45–120 MB Linux; 200–400 MB RAM en simulación) son estimaciones preliminares, no metas contractuales ni mediciones. Medir empaquetado, tamaño instalado y memoria PSS/RSS con método y dispositivo documentados. Priorizar funcionamiento estable en Android de 4 GB RAM y Linux Debian/Ubuntu; paginar perfiles/historial y media; limitar concurrencia; cargar contextos bajo demanda. Sin garantía de tiempos o consumo hasta medir.

Linux: build Flutter Linux + librería Rust nativa, .deb con arquitectura real, archivos y dependencias (incluida bóveda del SO cuando corresponda), ejecutable e integración visual, instalación/desinstalación auditadas. Android: ABI inicialmente según inventario del hardware y CI; al menos probar arm64 si es viable, añadir otras solo con evidencia. APK firmado para pruebas; no publicar ni cambiar firma/ID de aplicación existente sin autorización. Conservar compatibilidad de datos, informar si cambia ID o firma. Distinción clara entre APK de pruebas y distribución final.

## 9. Pruebas, CI y publicación

- Unitarias Rust (fmt/check/clippy/test), incluidos modelos, contratos, prompt, lorebooks, memoria, simulación, migraciones/importación. Flutter analyze/test, pruebas widget y golden de las UI originales. Fijar toolchain/dependencias, lockfiles, revisar compatibilidad exacta al instalar, no asumir versiones de la base.
- Integración Rust↔Flutter real en ambos sistemas, y API con mocks de HTTP/SSE + prueba voluntaria con credencial proporcionada por usuario de manera segura; no presupuestar llamadas sin autorización.
- Matriz 4 creadores × controles; matriz 4 combinaciones Char/User; pruebas de condiciones dinámicas, cambios de estado, persistencia, import/export.
- Migración de dataset sintético de la versión base, restauración, concurrencia y recuperación de errores.
- Workflows sobre la rama nueva con jobs de validación y compilación; artefactos .deb/.apk, hashes, logs y reporte. Smoke tests reales o emulador identificado; no confundirlos con hardware físico. No retocar jobs de publicación de main sin autorización.
- Prueba manual y aceptación del propietario, incluyendo UI original y paridad de los cuatro formularios. Hasta contar con todos los requisitos verificados no marcar R17 como completo, aunque los paquetes compilen.
- Fase final: proponer PR a main solamente con autorización. No merge automático, no cambiar default branch ni liberar instaladores oficiales por cuenta propia.

## 10. Incertidumbres que el agente debe resolver antes de sus módulos

- Los cuatro HTML verificados están en los archivos del propietario, no se encontraron por nombre en el código de la rama base. Solicitar adjuntos si no están disponibles; verificar SHA-256.
- Los detalles numéricos de memoria previa no quedaron recuperados en estas instrucciones; contrastar con decisiones del propietario y el código original.
- El inventario completo de la UI y la licencia de recursos se audita durante fase A. No se declara realizada una auditoría integral del repositorio.
- Elección exacta de crates, versiones, ABI, política de presupuesto y nombres finales de clases se documenta con pruebas de la fase A. No ampliar el alcance ni cambiar decisiones aprobadas silenciosamente.
