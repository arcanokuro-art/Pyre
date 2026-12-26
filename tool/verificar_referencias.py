#!/usr/bin/env python3
"""Comprueba las cuatro referencias locales sin copiar su contenido."""
import argparse
import hashlib
from pathlib import Path

REFERENCES = {
    "char-hombre": (83532, "cc8aafdd9ff0d07c4bea408822cb5d4b17159e77fa116f0cb3c6f0161a2a4f32"),
    "char-mujer": (99361, "6447949c662633c5e2ae94ed65df68b8d6d9892e49bddbb2aac3a93dca9c3e7c"),
    "user-hombre": (35845, "f04599fca0205c28e9fb48e331e23a040f9cbcf62d83e5441a171c69a42311f8"),
    "user-mujer": (51755, "39eaa684d1480ee11521c209e6399b1419908332d0baff21e027036021bb9f56"),
}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in REFERENCES:
        parser.add_argument("--" + name, required=True, type=Path)
    args = parser.parse_args()
    valid = True
    for name, (size, digest) in REFERENCES.items():
        path = getattr(args, name.replace("-", "_"))
        try:
            data = path.read_bytes()
            ok = len(data) == size and hashlib.sha256(data).hexdigest() == digest
        except OSError:
            ok = False
        print(f"{name}: {'correcto' if ok else 'no coincide o no se puede leer'}")
        valid &= ok
    raise SystemExit(0 if valid else 1)

if __name__ == "__main__":
    main()
