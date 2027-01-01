# Estado de la reconstrucción

Rama de trabajo: `development/pyre-rebuild`. No se ha autorizado una versión oficial.

## Primer incremento

- Se verificaron los cuatro HTML proporcionados contra tamaños y SHA-256 del Prompt Maestro. Los archivos originales permanecen privados.
- Se inspeccionaron la navegación Flutter, el chat, los modelos, el almacenamiento de memoria, las huellas de rama, los servicios de API y el ensamblador de prompts de la base.
- Se introdujo un workspace Rust con dominio, almacenamiento SQLite, simulación y superficie de puente.
- Se añadieron módulos de memoria con huellas compatibles con Dart, activación contextual de lorebooks y planificación de contexto con presupuesto.
- Se prepararon adaptadores HTTP/SSE de OpenAI compatible y Anthropic, con cancelación, límites de trabajos y lectura incremental mediante el puente. La interfaz nativa de trabajos está preparada. La migración del chat existente y las pruebas con proveedores reales siguen pendientes.
- El almacenamiento incluye revisiones de perfil, escritura transaccional y copia de SQLite. Aún falta migrar y restaurar datos de la aplicación original.
- La simulación valida ámbito, revisión, autorización, conocimiento, cronología, presupuesto de eventos, pausa y control del usuario. La aplicación del lote es atómica. Se añadió un planificador determinista de candidatos con modos clásico, dinámico y autónomo. La pantalla de simulación del chat permite preparar y confirmar reglas explícitas. Quedan pendientes la programación persistente de reglas, la herencia de eventos entre ramas y la integración automática con el contexto de respuesta.
- Se añadió inicialización del puente en Linux y Android y preparación de compilación nativa. La generación de bindings se realiza antes de compilar.
- La interfaz original se conserva durante la migración. Se prepararon cuatro vistas de formulario Flutter con esquemas de controles estáticos, listas repetibles y selección de recursos. Se conectaron al flujo de creación y edición de perfiles nuevos, con una proyección de compatibilidad para la biblioteca. Se conserva el documento completo en SQLite y en el registro de compatibilidad. Falta comprobar la paridad completa y migrar perfiles anteriores.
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
| R13 | Correcciones de localización en revisión. La aceptación visual completa sigue pendiente. |
| R14 | Puente Flutter/Rust y prueba SQLite nativa aprobados en Linux; falta prueba física en Android |
| R15 | Paquetes de pruebas Linux amd64 y Android ARM64 compilados en CI; instalación física pendiente |
| R16 | Planificador y pantalla de propuestas disponibles; falta integrar reglas persistentes, herencia de ramas y contexto del chat |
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

Se verificaron localmente los cuatro hashes y la sintaxis de los scripts de empaquetado. La cuarta ejecución aprobó Rust y el análisis Flutter, pero falló en dos pruebas nuevas de interfaz y en Android por la versión de Gradle. Se corrigieron las pruebas y se actualizó Gradle. Las ejecuciones quinta a undécima aprobaron las pruebas Rust y Clippy. Las pruebas Flutter llegaron a completarse en la séptima ejecución, pero Linux requería libnotify-dev. En Android se corrigieron Gradle, el complemento Android y el directorio de trabajo de cargo-ndk. Las ejecuciones posteriores verifican estas correcciones. Consultar el workflow de la revisión actual para conocer el resultado de compilación y empaquetado. No se han realizado pruebas físicas de instalación.


### Validación de la revisión 0a92f5c

La [ejecución 16](https://github.com/arcanokuro-art/Pyre/actions/runs/51913961411) aprobó los tres trabajos de CI.

- Rust registró 33 pruebas aprobadas y Clippy terminó correctamente.
- Flutter registró 2,442 pruebas aprobadas y 2 omitidas. La prueba de integración del puente nativo y las revisiones SQLite se ejecutó por separado y aprobó.
- Linux amd64 compiló y empaquetó el ejecutable. La extracción del paquete Debian confirmó la presencia de la biblioteca Rust.
- Android ARM64 compiló el APK y se comprobó la biblioteca Rust dentro del archivo.
- SHA-256 del Debian `db3b38a86c353626f1d524d02a53110d87788558f5b012ded8865aaf88f74c92`.
- SHA-256 del APK `74372825534b56d1d663d48af2c13bfa477b4254fca04e6e4df14f6a46b606bf`.

Los archivos de CI son artefactos de prueba. El APK usa la firma de depuración cuando no se configura un almacén de claves. No se verificó la instalación en dispositivos físicos ni se publicó una versión oficial. Los resultados no acreditan la aceptación completa de R01–R17. Siguen pendientes la paridad integral de los creadores, la migración de datos anteriores, la traducción completa, la integración de API y memoria con el chat, y las pruebas visuales y funcionales en hardware.

## Localización de la interfaz

R13 fija es-MX como único idioma de la interfaz, incluidos los controles de Flutter. Se corrigieron las etiquetas «Personajes», «Buscar personaje», «Etiquetas» y «Conversaciones», además de diálogos, ajustes, ayudas, errores y estados alternativos. Las opciones de los creadores se traducen al mostrarse y conservan sus valores originales. Se mantienen las claves JSON, los datos guardados y las instrucciones internas del modelo.

La auditoría se ejecuta con `python3 tool/auditar_es_mx.py`. Con `--informe` muestra candidatos detectados mediante reglas de contexto y vocabulario en Dart y Rust. El inventario permite detectar candidatos nuevos. Incluye falsos positivos de protocolos, instrucciones internas, nombres y datos. El análisis heurístico no identifica todas las interpolaciones ni acredita por sí solo una interfaz completamente traducida. `--estricto` informa mediante un código de salida distinto de cero si quedan candidatos, incluidos los falsos positivos.

Las pruebas `test/r13_localizacion_test.dart` ejercitan las etiquetas de biblioteca, los cuatro formularios y pantallas de ajustes, conexiones, memoria, respaldo y almacenamiento. Se generan capturas de widgets en tamaños Linux y Android simulados mediante `--dart-define=R13_CAPTURAS=true`. La matriz existente comprueba también menús en orientación horizontal y texto ampliado. Estas pruebas no equivalen a instalar y recorrer los paquetes en Ubuntu y Android reales. Las pantallas de chat con datos y simulación nativa, los menús secundarios y los recursos de cada perfil necesitan revisión visual adicional en dispositivos.

El workflow de esta rama ejecuta las pruebas, guarda capturas y compila paquetes de prueba para Linux y Android ARM64. Los resultados de la revisión actual se consultan en GitHub Actions. No se publica una versión oficial ni se modifica main.
