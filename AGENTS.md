# Pyre — instrucciones para agentes de desarrollo

Trabaja exclusivamente en la rama `development/pyre-rebuild` del repositorio `arcanokuro-art/Pyre`. La rama `main` se conserva intacta hasta autorización expresa del propietario. No hagas merge, no cambies la rama predeterminada, no publiques releases y no uses force-push.

Antes de modificar código, lee íntegramente, en este orden:

1. [Prompt Maestro de Desarrollo](docs/rebuild/PROMPT_MAESTRO_DESARROLLO.md).
2. [Prompt Maestro de Roleplay](docs/rebuild/PROMPT_MAESTRO_ROLEPLAY.md).
3. [Arquitectura técnica modular](docs/rebuild/ARQUITECTURA_TECNICA.md).

Los tres documentos constituyen la especificación de la reconstrucción. Si falta una fuente, existe una contradicción o se requiere modificar un requisito aprobado, solicita la decisión del propietario. No inventes campos, recursos, configuraciones o reglas para resolver la ausencia de una referencia. Mantén los avisos de licencia y las atribuciones del proyecto.

Verifica los cuatro HTML del propietario con las huellas SHA-256 indicadas en el Prompt Maestro antes de implementar los creadores. El repositorio es público: usa copias de trabajo autorizadas y fixtures sintéticos, no publiques archivos privados, datos personales ni secretos. Toda modificación posterior debe quedar trazable mediante commits, pruebas reales y un informe de estado verificable.
