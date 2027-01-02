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
| R13 | Correcciones y pruebas automatizadas aprobadas en CI. La aceptación visual completa sigue pendiente. |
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

R13 fija es-MX como único idioma de la interfaz, incluidos los controles de Flutter. Se corrigieron «Personajes», «Buscar personaje», «Etiquetas» y «Conversaciones», además de diálogos, ajustes, ayudas, errores y estados alternativos. Las opciones de los creadores se traducen al mostrarse y conservan sus valores originales. Se mantienen las claves JSON, los datos guardados y las instrucciones internas del modelo.

La auditoría se ejecuta con `python3 tool/auditar_es_mx.py`. Con `--informe` muestra candidatos detectados mediante reglas de contexto y vocabulario en Dart y Rust. El inventario detecta candidatos nuevos y se comprueban regresiones específicas de la revisión visual. Incluye falsos positivos de protocolos, instrucciones internas, nombres y datos. `--estricto` falla si queda cualquier candidato, incluidos los falsos positivos. El análisis heurístico no identifica todas las interpolaciones ni acredita por sí solo una interfaz completamente traducida.

### Evidencia de localización

La [ejecución 32](https://github.com/arcanokuro-art/Pyre/actions/runs/53116267581), revisión `689febe`, aprobó Rust, Linux y Android ARM64. Flutter registró 2,468 pruebas aprobadas y 2 omitidas. Las 26 pruebas de capturas iniciales aprobaron. Se revisaron visualmente capturas de biblioteca en tamaño Linux y de conversaciones, creador de personaje mujer y conexiones en tamaño Android. Las capturas usan el tema de Pyre y una fuente de revisión en Linux.

El Debian y el APK de esa ejecución se generaron como artefactos de prueba. Sus SHA-256 fueron `60040bf485998185f20716fe5bb830888565995e46d5ae3c7dd0696124830f15` y `1806b7c9188ff8d5d917e1a7a9778f981676ef420c54c16753e183badd382028`, respectivamente. La revisión posterior amplía las capturas a más pantallas y corrige textos adicionales de importación y simulación.

### Alcance y pendientes

Las pruebas de widgets simulan tamaños y temas de plataforma. No se instalaron los paquetes en una laptop Ubuntu ni en un dispositivo Android físico. La revisión visual de todos los estados, menús secundarios, diálogos, perfiles con datos reales y la simulación con el núcleo nativo sigue pendiente. Los textos de excepciones de bibliotecas externas y las interpolaciones dinámicas requieren revisión adicional. Los candidatos heurísticos deben clasificarse antes de aceptar R13.

El workflow guarda capturas y compila paquetes de prueba. No publica una versión oficial ni modifica main.

### Validación ampliada

La [ejecución 35](https://github.com/arcanokuro-art/Pyre/actions/runs/53119922845), revisión `c0615b2`, aprobó los trabajos de Rust, Linux y Android ARM64. Flutter registró 2,491 pruebas aprobadas y 2 omitidas. Las 49 pruebas específicas de localización aprobaron, incluidas pantallas adicionales y un control con texto ampliado. Se ajustó la distribución de las etiquetas de controles deslizantes para evitar desbordamientos en pantallas estrechas.

La auditoría estática informó 190 candidatos heurísticos. Queda pendiente clasificarlos y verificar los estados no cubiertos en dispositivos reales. La aprobación de CI no implica la aceptación completa de R13.

Los artefactos `pyre-linux-deb-pruebas` y `pyre-android-arm64-pruebas` contienen los paquetes de prueba. SHA-256 del Debian `f459a3370aace723d1070827d37049ed0099689abc3ebeea83292879e56e041f` y del APK `4620e84a846a468237b00fab33f26ba7a7534501726713d4c87848b0f85ff563`.

## R13 · Revisión de errores y textos dinámicos

Se revisaron avisos de almacenamiento, errores de conexión y API, mensajes del creador, importación, exportación, nombres generados y opciones visibles de los creadores. Los errores externos se presentan con mensajes en español y códigos HTTP cuando corresponden. Las claves JSON, identificadores, nombres guardados y valores de opciones se conservan.

La auditoría admite `--clasificar` para separar instrucciones internas, recursos de protocolo, posibles identificadores y candidatos de presentación. La clasificación es orientativa y los candidatos de presentación e identificadores requieren revisión del contexto. Se añadieron pruebas de la auditoría y de los mensajes de error.

La ejecución local de la auditoría detectó 175 candidatos heurísticos. Las pruebas de Python aprobaron 3 casos. El entorno local carece de Flutter y Android, por lo que la compilación y las pruebas de Flutter se ejecutan en GitHub Actions. Las capturas automatizadas cubren tamaños de pantalla simulados. Queda pendiente la revisión de todos los estados en equipos físicos Ubuntu y Android. R13 permanece abierto.

### Validación de errores dinámicos

La [ejecución 53154327867](https://github.com/arcanokuro-art/Pyre/actions/runs/53154327867), revisión `bb13ee4`, aprobó los trabajos de Rust, Linux y Android ARM64. Flutter aprobó 2,495 pruebas y omitió 2. Las 49 pruebas de localización y las 3 pruebas de la auditoría de Python aprobaron. Se generaron los artefactos de prueba `pyre-linux-deb-pruebas`, `pyre-android-arm64-pruebas` y `r13-capturas-widget`.

SHA-256 del Debian `98a220f87cb13148e0224a29a94af5cfd3416839d210487d2e97c08aec984f1f` y del APK `6c85ba037e23117f277e98b3eda3b4d15fc33a1f7a4c3299f8f51ed30772eb75`.

Se corrigió después de esa ejecución la presentación de un marcador interno del creador y de avisos locales sin proveedor. La revisión posterior se valida en el flujo de GitHub Actions de la rama. Las capturas se generaron mediante pruebas de widgets con tamaños simulados. La descarga local del archivo de capturas devolvió HTTP 503, por lo que no se pudo completar su inspección visual en esta revisión. Sigue pendiente la comprobación en dispositivos físicos y de los candidatos heurísticos restantes.

## R01–R10 · Auditoría de continuación

Base revisada [c5d6783](https://github.com/arcanokuro-art/Pyre/commit/c5d6783). Los porcentajes expresan estados de aceptación. Un 50 % indica implementación parcial y requiere todavía evidencia funcional. No se considera aceptado ningún requisito solo por compilar.

| Requisito | Estado | Implementado y corregido | Pendiente y límites |
|---|---|---|---|
| R01 | 50 % | Formularios conservados. Se fijó el fondo de las secciones plegables al tema para evitar superficies grises. Pruebas de widgets y capturas simuladas existentes. | Comparar todas las pantallas y estados con la interfaz original en Ubuntu, Android y tabletas. Revisar desplazamiento y desbordamientos físicos. |
| R02 | 50 % | Chat original con streaming, edición, variantes y cancelación. El contexto del creador reconstruido incorpora datos de perfiles activos como datos narrativos. | Verificar las cuatro combinaciones con un proveedor real y completar la migración del ensamblador y del transporte a Rust. |
| R03 | 50 % | Checkpoints con huellas de contenido y camino. El ensamblador consulta la validación Rust para el camino activo y conserva compatibilidad si el puente no está disponible. Se descartan anclas negativas y registros eliminados. | Persistencia y recuperación completas en SQLite, contradicciones y pruebas prolongadas de ramas. No se cambiaron parámetros de memoria. |
| R04 | 50 % | Adaptadores originales de API y pruebas simuladas. Adaptadores Rust con pruebas de HTTP/SSE y cancelación. Se añadió `cargo check` al flujo. | Integrar todas las capacidades y parámetros del transporte Rust con el chat. No hay credenciales ni autorización para pruebas con proveedores reales en este entorno. |
| R05 | 50 % | Cuatro HTML comprobados localmente contra sus SHA-256. Los controles fijos muestran su valor y se validan los campos obligatorios visibles al guardar. Rust valida valores fijos del inventario, impide cambiar el tipo y eliminar campos fijos existentes. SQLite conserva revisiones. | Paridad completa de controles dinámicos y constantes de transición. Faltan pruebas funcionales de todas las combinaciones y validación del inventario campo por campo. |
| R06 | 50 % | Controles de vínculos en creadores y estado narrativo con validación de eventos existentes. | CRUD e historial de relaciones por historia, recuperación contextual y evidencia de evolución aún no integrados integralmente. |
| R07 | 50 % | Biblioteca y activación contextual existentes, prioridades, pruebas de alcance e importación. | Migración de la selección y el presupuesto a Rust y separación completa de datos importados de instrucciones privilegiadas, incluidos marcadores de presets. |
| R08 | 50 % | Recursos 2D originales y asociaciones en formularios. | Verificar todos los estados y su recuperación contextual durante el roleplay en ambas plataformas. |
| R09 | 50 % | Selección, galería, referencias locales y vistas previas existentes. | Verificar organización, archivos faltantes, carga progresiva e instalación en Android y Linux. |
| R10 | 50 % | Historial, variantes y ramas existentes. Validación de memoria del camino activo en el chat y pruebas de huellas. | Prueba de cierre y reapertura de múltiples historias y ramas con persistencia SQLite completa. |

### Evidencia y limitaciones de esta revisión

- Se verificaron los cuatro archivos privados con `tool/verificar_referencias.py`. No se incorporaron al repositorio.
- La auditoría `tool/auditar_es_mx.py` y las tres pruebas de Python aprobaron localmente. Persisten 175 candidatos heurísticos de R13 que requieren clasificación contextual.
- Se añadieron pruebas de invariantes y revisiones SQLite en Rust, paridad de memoria mediante el puente nativo, proyección de perfiles y valores fijos en Flutter.
- El entorno local no dispone de Flutter, Rust ni Android SDK. Las pruebas y compilaciones se ejecutan mediante GitHub Actions. No se dispuso de credenciales API ni dispositivos físicos para pruebas reales.
- La revisión visual física y las mediciones de estabilidad y rendimiento siguen pendientes. Los paquetes de CI son de prueba y no constituyen aceptación funcional.

### Resultados de CI de la revisión R01–R10

La [ejecución 53261246562](https://github.com/arcanokuro-art/Pyre/actions/runs/53261246562) de [938d817](https://github.com/arcanokuro-art/Pyre/commit/938d8177ad905336987da9e31e877b34394bbc6c) aprobó los trabajos Rust, Linux y Android ARM64. Se ejecutaron Cargo Check, Clippy y pruebas Rust, Flutter Analyze, pruebas Flutter, integración del puente nativo y revisión de paquetes. Flutter registró 2,498 pruebas aprobadas y 2 omitidas. Las 49 pruebas específicas de localización aprobaron.

Los artefactos de prueba se encuentran en esa ejecución de GitHub Actions.

| Paquete | SHA-256 |
|---|---|
| Debian amd64 | `9e97f8143191dd9ceca79d5df039a3ce746e8fc6a35ebc9aed3a1150a7039783` |
| Android ARM64 | `4f8ffc9ca4938ca7b0cfbd25c6c4a26da71a7b09bd79b20c4cf180306edf376a` |

La aprobación de CI acredita compilación y pruebas automatizadas. La aceptación de cada requisito permanece sujeta a las verificaciones pendientes indicadas en la tabla. No se realizó instalación física ni se usaron credenciales de proveedores externos.
