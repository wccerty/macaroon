"""Build a small allowlisted static site. No source tree or user data is copied."""
import json
from pathlib import Path
import shutil
import subprocess

root = Path(__file__).resolve().parents[1]
site = root / "_build" / "site"
output = subprocess.check_output(
    ["moon", "build", "playground", "--target", "wasm-gc", "--release", "--output-json"],
    cwd=root,
)
artifacts = [json.loads(line) for line in output.splitlines() if line.startswith(b"{")]
wasm, = [item["path"] for item in artifacts if item.get("$message_type") == "artifact"
         and item["target_backend"] == "wasm-gc" and item["path"].endswith(".wasm")]
site.mkdir(parents=True, exist_ok=True)
files = {"index.html", "style.css", "app.mjs", "engine.mjs"}
if any(p.name not in files | {"engine.wasm"} for p in site.iterdir()):
    raise RuntimeError("Unexpected files in _build/site")
for name in files:
    shutil.copyfile(root / "playground" / "web" / name, site / name)
shutil.copyfile(root / wasm, site / "engine.wasm")
print("Built _build/site with", (site / "engine.wasm").stat().st_size, "Wasm bytes")
