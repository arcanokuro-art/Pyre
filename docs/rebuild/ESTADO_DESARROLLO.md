# Estado de la reconstrucción

Rama de trabajo: `development/pyre-rebuild`. No se ha autorizado una versión oficial.

## Primer incremento

- Se verificaron los cuatro HTML proporcionados contra tamaños y SHA-256 del Prompt Maestro. Los archivos originales permanecen privados.
- Se inspeccionaron la navegación Flutter, el chat, los modelos, el almacenamiento de memoria, las huellas de rama, los servicios de API y el ensamblador de prompts de la base.
- Se introdujo un workspace Rust con dominio, almacenamiento SQLite, simulación y superficie de puente.
- Se añadieron módulos de memoria con huellas compatibles con Dart, activación contextual de lorebooks y planificación de contexto con presupuesto.
- Se prepararon adaptadores HTTP/SSE de OpenAI compatible y Anthropic. Las pruebas locales de estos adaptadores y su integración con el chat están pendientes de CI.
- El almacenamiento incluye revisiones de perfil, escritura transaccional y copia de SQLite. Aún falta migrar y restaurar datos de la aplicación original.
- La simulación valida ámbito, revisión, autorización, conocimiento, cronología, presupuesto de eventos, pausa y control del usuario. La aplicación del lote es atómica. El motor todavía no tiene planificador conectado al chat ni llamadas de API.
- Se añadió inicialización del puente en Linux y Android y preparación de compilación nativa. La generación de bindings se realiza antes de compilar.
- La interfaz original se conserva durante la migración. Se prepararon cuatro vistas de formulario Flutter con esquemas de controles estáticos, listas repetibles y selección de recursos. Todavía no están conectadas al flujo de creación, ni se ha verificado su paridad completa.
- Quedan pendientes las asociaciones de lorebooks y avatar en su lugar nativo, las condiciones y el orden de todos los controles dinámicos, la integración con la biblioteca y el chat, y la comparación visual.

## Estado de requisitos

| Requisito | Estado |
| --- | --- |
| R01–R02 | Base conservada, falta comparar y probar capturas y flujos |
| R03 | Semántica de checkpoints de la base inspeccionada, migración pendiente |
| R04 | Adaptadores de la base por migrar y probar |
| R05–R09 | Formularios y recursos en desarrollo, pendientes de integración y pruebas de paridad |
| R10–R11 | Historial e intercambio pendientes de integración |
| R12 | SQLite inicial, falta migración, restauración y bóveda |
| R13 | Traducción completa pendiente |
| R14 | Estructura inicial y puente preparado, integración pendiente de validación |
| R15 | Configuración inicial Linux y Android ARM64, empaquetado e instalación pendientes |
| R16 | Validador de eventos inicial, planificador e integración pendientes |
| R17 | Matriz y pruebas finales pendientes |

Ningún requisito completo se da por aceptado en este incremento.

## Auditoría de referencias

La inspección estática encontró 15 secciones HTML en cada Char y 8 en cada User, contando las secciones auxiliares. Se contaron 134 y 85 controles con `data-key` en Char Mujer y Hombre respectivamente, y 88 y 40 en User Mujer y Hombre. Estos recuentos excluyen controles creados por JavaScript. Queda pendiente inventariar sus opciones y eventos dinámicos, incluidos relaciones, mensajes, reglas, expresiones, ocupaciones e historia.

Los HTML y sus datos no se incluyen en el repositorio. Para verificar copias locales:

```bash
python3 tool/verificar_referencias.py --char-hombre /ruta/char-hombre.html --char-mujer /ruta/char-mujer.html --user-hombre /ruta/user-hombre.html --user-mujer /ruta/user-mujer.html
```

## Compilación de desarrollo

Se requieren Flutter compatible con `pubspec.yaml`, Rust estable y el generador del puente 2.11.1. Para Android ARM64 se requieren Android SDK, NDK, el objetivo Rust `aarch64-linux-android` y cargo-ndk. Configurar `ANDROID_NDK_HOME` con la ruta del NDK instalado.

```bash
flutter pub get
cargo install flutter_rust_bridge_codegen --version 2.11.1 --locked
flutter_rust_bridge_codegen generate
cargo test --manifest-path rust/Cargo.toml --workspace
flutter analyze
flutter test
flutter build linux --release
# Con el NDK y cargo-ndk instalados
flutter build apk --release --target-platform android-arm64
```

Los bindings se generan localmente o en CI. El workflow de validación no publica releases ni modifica ramas. Los artefactos de CI son de prueba. La compilación no sustituye las pruebas de instalación y uso en hardware.

## Evidencia y límites

La verificación de los cuatro hashes y la sintaxis de los scripts de empaquetado se ejecutaron localmente. La tercera ejecución aprobó 16 pruebas Rust y Clippy. La generación del puente reveló un conflicto de documentación Rust que se corrigió. La compilación y las pruebas de interfaz requieren una nueva ejecución de CI. El entorno de preparación carecía de Rust y Flutter, por lo que las pruebas de compilación se delegan al workflow de la rama. Consultar sus resultados antes de considerar válido el puente o los paquetes. Queda pendiente registrar resultados concretos de CI y pruebas físicas.
