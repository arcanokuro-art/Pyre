#!/usr/bin/env python3
"""Comprueba regresiones conocidas de R13 y la configuración de los creadores.

Los identificadores de intercambio, instrucciones al modelo, datos del usuario
y nombres de proveedores se conservan en su formato original.
"""
from pathlib import Path
import json
import re
import sys

root = Path(__file__).resolve().parents[1]
errors = []
main = (root / 'lib/main.dart').read_text()
for required in ("locale: const Locale('es', 'MX')",
                 "supportedLocales: const [Locale('es', 'MX')]",
                 'GlobalMaterialLocalizations.delegates'):
    if required not in main:
        errors.append(f'Falta configuración de idioma: {required}')

# Estas frases ya se localizaron. Detectar su reaparición en controles visibles.
forbidden = (
    'Chat info', 'No chats yet', 'New chat', 'Chat Settings',
    'API Connections', 'Change avatar', 'Resume a draft or start fresh',
    'Set up a provider first.', 'No significant changes detected.',
    'Only this message', 'This message and after', 'Where it runs',
    'Creator tips', 'Wide desktop layout', 'Vincular lorebook',
)
literal = re.compile(r"""(?:\b(?:Text|SelectableText|_MoreRow|_DialogFieldLabel)\s*\(\s*|\b(?:label|labelText|hintText|tooltip|title|subtitle)\s*:\s*)['"]([^'"\n]+)['"]""")
for folder in ('lib/screens', 'lib/widgets', 'lib/features/creators'):
    for path in (root / folder).rglob('*.dart'):
        for number, line in enumerate(path.read_text().splitlines(), 1):
            if line.lstrip().startswith('//'):
                continue
            for match in literal.finditer(line):
                if match.group(1) in forbidden:
                    errors.append(f'{path.relative_to(root)}:{number}: {match.group(1)}')

schemas = json.loads((root / 'assets/rebuild/creadores.json').read_text())
expected = {'char_hombre': 85, 'char_mujer': 134, 'user_hombre': 41, 'user_mujer': 89}
if set(schemas) != set(expected):
    errors.append('Cambió el conjunto de creadores aprobados.')
for kind, count in expected.items():
    sections = schemas.get(kind, {}).get('sections', [])
    fields = [field for section in sections for field in section['fields']]
    if len(fields) != count:
        errors.append(f'{kind}: se esperaban {count} campos y hay {len(fields)}.')
if errors:
    print('\n'.join(errors), file=sys.stderr)
    sys.exit(1)
print('R13: configuración es-MX, controles revisados y cuatro creadores verificados.')
