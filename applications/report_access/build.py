"""Build the native CLI and the HTTP service's MoonBit module. Run from any cwd."""

import json
import os
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parent
BIN = ROOT / "_build" / "bin"


def build(package, backend, filename):
    output = subprocess.check_output(
        ["moon", "build", package, "--target", backend, "--release", "--output-json"],
        cwd=ROOT,
    )
    for line in output.splitlines():
        if not line.startswith(b"{"):
            continue
        result = json.loads(line)
        if result.get("$message_type") == "artifact" and result["target_backend"] == backend:
            BIN.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / result["path"], BIN / filename)
            print((BIN / filename).relative_to(ROOT))
            return
    raise RuntimeError(f"Missing {backend} artifact for {package}")


if __name__ == "__main__":
    build("macaroon", "native", "macaroon.exe" if os.name == "nt" else "macaroon")
    build("bridge", "js", "access.mjs")
