#!/usr/bin/env python3
"""Auditoría estática de R13. No modifica fuentes ni datos guardados.

Busca cadenas en contextos de presentación Dart y errores Rust. La detección
heurística requiere revisión humana de interpolaciones y textos externos.
"""
from pathlib import Path
import argparse
import hashlib
import json
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
BASELINE = ROOT / 'tool/es_mx_candidatos.json'
EN = set("""the an and or of to for with from is are was were you your this that
these those not in on by at as it its if when will can be has have use used only
all new add remove delete save cancel edit open close select choose enter click
tap show hide load loading failed error unable would should must please try again
before after then now here there more less than into without about back next done
start stop reset clear search find replace copy paste import export download upload
connect disconnect pair paired settings general advanced default enabled disabled
enable disable yes none name title description character characters user users chat
chats persona personas profile profiles library folder folders tag tags model models
provider providers memory message messages prompt prompts system text file files image
images gallery history role roles input output result source sources type value
options option tool tools help warning success information details view link linked
unlink bind bound attached attachment attachments scene world simulation narrative
relationship relationships event events rules rule log logs network device server local
remote storage data backup restore update updates version retry retrying refresh
generating generate generated generation response request token tokens key keys account
privacy permissions access test connection sort recent favorites unread read write empty
available unavailable unknown untitled missing nothing something invalid required saved
current previous first last single group active inactive regular expression match matches
filter filters working successfully cannot failed displays display kept yet""".split())
ES = set("""el la los las un una unos unas de del al y o u en por para con sin que se
su sus tu tus este esta estos estas es son no sí más menos lo como cómo cuando dónde
desde hasta sobre entre puede puedes debes hay aún aun ya aquí ahí solo sólo nombre
nombres personaje personajes perfil perfiles guardar guardado cambios cambio nuevo nueva
nuevos nuevas seleccionar selecciona editar eliminar cancelar aceptar cerrar abrir buscar
búsqueda etiqueta etiquetas conversación conversaciones libro libros conocimientos ajustes
configuración conexión conexiones memoria archivo archivos imagen imágenes galería recursos
historial mensaje mensajes error errores pudo revisar vuelve intenta debe disponible
opciones opción campo campos requerido actual predeterminado todos todas otro otra ninguno
ninguna fue proveedor proveedores red dispositivo servidor local datos respaldo ayuda
mostrar ocultar importar exportar continuar cargar cargando crear creado creada selección
instrucción instrucciones activar activado desactivado se conserva encuentra falló
fallo pantalla ventana menú herramienta herramientas detalles información""".split())
# Incluye argumentos nombrados y funciones auxiliares de presentación.
SITE = re.compile(r"""(?:\b(?:Text|SelectableText|TextSpan|Tooltip|_row|_section|
_sectionLabel|_SectionLabel|_menuSectionLabel|sectionHeader|hint|_toast|_catCheck|
_SlashRow|_bulletRow|_Pill|_sectionHeader|_DialogFieldLabel)\s*\(|\b(?:labelText|
hintText|tooltip|title|subtitle|label|helperText|errorText|confirmLabel|cancelLabel|
description|semanticsLabel|semanticLabel|hint|content|message|sublabel|collapsedLabel|
expandedLabel|_error|_nameError)\s*[:=]|\breturn\s+|[?:]\s*)\s*(?:const\s*)?$""",
    re.X)
LITERAL = re.compile(r"""(?<![\w])(?P<raw>r)?(?P<q>['"])(?P<v>(?:\\.|(?!(?P=q))[^\n\\])*)(?P=q)""")
INTERPOLATION = re.compile(r'\$\{[^}]*\}|\$\w+')
# Errores de presentación del dominio Rust y mensajes enviados al puente.
RUST_SITE = re.compile(r'(?:DomainError::(?:new|validation|storage)|(?:Err|map_err|bail|anyhow|format)!)\s*\([^;\n]*$')
KNOWN = ('Characters', 'Search Character', 'Tags', 'Chats', 'API Connections',
         'No chats yet', 'Chat Settings', 'Change avatar')

def english_candidate(value):
    value = INTERPOLATION.sub('', value)
    # Marcadores de presentación internos, nunca texto renderizado.
    value = re.sub(r'<<PYRE_ERR_DETAILS(?:_END)?>>', '', value)
    if re.search(r'https?://|package:|^\s*[/#]|^\s*[A-Z_]+:\s*$', value):
        return False
    words = re.findall(r'[A-Za-zÀ-ÿ]+', value)
    if not words:
        return False
    lower = [w.lower() for w in words]
    en = sum(w in EN for w in lower)
    es = sum(w in ES for w in lower)
    return en > es and (en >= 2 or len(words) == 1 and en == 1)

def candidates():
    found = {}
    for folder, pattern in [('lib', '*.dart'), ('rust/crates', '*.rs')]:
        for path in sorted((ROOT / folder).rglob(pattern)):
            rel = path.relative_to(ROOT).as_posix()
            if '/bridge/' in rel or 'frb_generated' in rel or '/target/' in rel:
                continue
            lines = path.read_text(encoding='utf-8').splitlines()
            for n, line in enumerate(lines, 1):
                if line.lstrip().startswith(('//', '*', '///')):
                    continue
                for match in LITERAL.finditer(line):
                    prefix = line[:match.start()]
                    value = match['v']
                    site = SITE.search(prefix) if path.suffix == '.dart' else RUST_SITE.search(prefix)
                    if not site or not english_candidate(value):
                        continue
                    key = hashlib.sha256((rel + '\0' + value).encode()).hexdigest()
                    if key not in found:
                        found[key] = {'archivo': rel, 'linea': n, 'texto': value}
    return found

# Estas rutas contienen instrucciones para modelos, no etiquetas de interfaz.
PROMPT_FILES = {
    'chat_prompt_builder.dart', 'creator_build_prompts.dart',
    'card_assist_prompts.dart', 'image_describe.dart',
    'lorebook_architect_prompts.dart', 'female_char_dynamics.dart',
    'male_char_dynamics.dart', 'scene_background.dart',
}

def classify_candidate(item):
    """Clasifica únicamente contextos conocidos; el resto requiere revisión."""
    path = Path(item['archivo'])
    value = item['texto']
    if path.parent.as_posix() == 'lib/services' and path.name in PROMPT_FILES:
        return 'instrucción interna'
    if value.startswith(('data:', 'asset:', 'package:', '{\"error\":')):
        return 'protocolo o recurso'
    if re.fullmatch(r'[a-z][a-zA-Z_]*', value) and value in {
        'system', 'user', 'assistant', 'character', 'persona', 'none',
        'first', 'characters', 'edit', 'delete', 'recent', 'show', 'chat',
        'image', 'settings', 'before', 'after', 'unknown',
    }:
        return 'posible identificador, revisar contexto'
    return 'revisar presentación'

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--informe', action='store_true', help='Mostrar candidatos para revisión')
    parser.add_argument('--clasificar', action='store_true', help='Clasificar candidatos sin aprobarlos automáticamente')
    parser.add_argument('--estricto', action='store_true', help='Fallar ante cualquier candidato heurístico')
    parser.add_argument('--crear-inventario', action='store_true', help='Guardar inventario inicial para revisión')
    args = parser.parse_args()
    errors = []
    # Las directivas mal insertadas en comentarios pueden romper la compilación.
    for path in (ROOT / 'lib').rglob('*.dart'):
        for number, line in enumerate(path.read_text(encoding='utf-8').splitlines(), 1):
            if line.startswith('import ') and line[7:8] not in (chr(39), chr(34)):
                errors.append(f'Directiva import inválida: {path.relative_to(ROOT)}:{number}')
    main_dart = (ROOT / 'lib/main.dart').read_text()
    for required in ("locale: const Locale('es', 'MX')",
                     "supportedLocales: const [Locale('es', 'MX')]",
                     'GlobalMaterialLocalizations.delegates'):
        if required not in main_dart:
            errors.append(f'Falta configuración es-MX: {required}')
    schemas = json.loads((ROOT / 'assets/rebuild/creadores.json').read_text())
    expected = {'char_hombre': 85, 'char_mujer': 134, 'user_hombre': 41, 'user_mujer': 89}
    if set(schemas) != set(expected):
        errors.append('Cambió el conjunto de creadores aprobados.')
    for kind, count in expected.items():
        fields = [f for s in schemas.get(kind, {}).get('sections', []) for f in s['fields']]
        if len(fields) != count:
            errors.append(f'{kind}: {len(fields)} campos, se esperaban {count}.')
    # Regresiones concretas en la pantalla y la navegación.
    for file, labels in {
        'lib/screens/characters_screen.dart': ('Personajes', 'Buscar personaje', 'Etiquetas'),
        'lib/main.dart': ('Conversaciones',),
    }.items():
        content = (ROOT / file).read_text()
        for label in labels:
            if label not in content:
                errors.append(f'Falta «{label}» en {file}.')
    # Textos de presentación que reaparecieron durante la revisión visual.
    for file, forbidden in {
        'lib/screens/chat_settings_screen.dart': ("_sectionLabel('Chat experience')",),
        'lib/screens/chats_screen.dart': ("title: 'Aún no hay chats'", "Text('Nuevo chat')"),
        'lib/screens/chat_import_flow.dart': ("Pyre JSON (full fidelity)",),
        'lib/screens/chats_of_character_screen.dart': (" · Party mode",),
        'lib/screens/customize_chat_sheet.dart': (" · app default",),
        'lib/services/chat_import.dart': ("Invalid JSON",),
        'lib/services/token_estimate.dart': ("}k tokens",),
        'lib/services/secure_keys.dart': ("final msg = '$op failed:",),
        'lib/features/creators/creator_session.dart': ("_error = error.toString()",),
        'lib/state/app_store.dart': ("expected a list, got", "secure key hydration", "failed to seed bundled content"),
        'lib/main.dart': ("${character.name} world",),
    }.items():
        content = (ROOT / file).read_text()
        for literal in forbidden:
            if literal in content:
                errors.append(f'Volvió un texto sin traducir en {file}: {literal}')
    found = candidates()
    if args.crear_inventario:
        BASELINE.write_text(json.dumps(found, ensure_ascii=False, indent=2) + '\n')
    baseline = json.loads(BASELINE.read_text()) if BASELINE.exists() else {}
    if args.informe:
        for item in found.values():
            print(f"{item['archivo']}:{item['linea']} {item['texto']}")
    if args.clasificar:
        from collections import Counter
        counts = Counter()
        for item in found.values():
            category = classify_candidate(item)
            counts[category] += 1
            print(f"{category} | {item['archivo']}:{item['linea']} | {item['texto']}")
        print('Resumen:', dict(counts))
    for key in found.keys() - baseline.keys():
        item = found[key]
        errors.append(f"Nuevo candidato: {item['archivo']}:{item['linea']} {item['texto']}")
    if args.estricto and found:
        errors.append(f'Quedan {len(found)} candidatos heurísticos por revisar.')
    if errors:
        print('\n'.join(errors), file=sys.stderr)
        return 1
    print(f'R13: configuración y cuatro creadores correctos. '
          f'{len(found)} candidatos heurísticos inventariados. '
          'Consulta --informe para revisar el contexto.')
    return 0

if __name__ == '__main__':
    sys.exit(main())
