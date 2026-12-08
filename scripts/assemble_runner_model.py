#!/usr/bin/env python3
"""Reassemble the runner GLB when it is stored as GitHub-sized chunks."""

from __future__ import annotations

import hashlib
import shutil
import tempfile
from pathlib import Path


MODEL_SHA256 = "fe1954e5714e2c4888db49e05c0fb23335757e9ff21b2c7ac4564bb55aff7173"


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as model:
        for block in iter(lambda: model.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def main() -> None:
    model = Path(__file__).resolve().parents[1] / "assets/community/sam_runner.glb"
    if model.exists():
        if sha256(model) != MODEL_SHA256:
            raise SystemExit(f"Existing model failed SHA-256 verification: {model}")
        print("Runner model is already present and verified.")
        return

    parts = sorted(model.parent.glob(f"{model.name}.part-*"))
    if not parts:
        raise SystemExit(f"Runner model chunks not found beside {model}.")

    temporary_path: Path | None = None
    try:
        with tempfile.NamedTemporaryFile(dir=model.parent, delete=False) as output:
            temporary_path = Path(output.name)
            for part in parts:
                with part.open("rb") as source:
                    shutil.copyfileobj(source, output)

        if sha256(temporary_path) != MODEL_SHA256:
            raise SystemExit("Reassembled runner model failed SHA-256 verification.")

        temporary_path.replace(model)
        print(f"Reassembled and verified runner model from {len(parts)} chunks.")
    finally:
        if temporary_path is not None and temporary_path.exists():
            temporary_path.unlink()


if __name__ == "__main__":
    main()
