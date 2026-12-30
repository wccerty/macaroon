"""Build and exercise the native grant tool from the source checkout."""
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess

root = Path(__file__).resolve().parents[1]
output = subprocess.check_output(
    ["moon", "build", "state/cli", "--target", "native", "--release", "--output-json"],
    cwd=root,
)
items = [json.loads(line) for line in output.splitlines() if line.startswith(b"{")]
artifact, = [item["path"] for item in items if item.get("$message_type") == "artifact"
             and item["package"] == "wccerty/macaroon/state/cli"]
exe = root / "_build/bin" / ("macaroon-grant.exe" if os.name == "nt" else "macaroon-grant")
exe.parent.mkdir(parents=True, exist_ok=True)
shutil.copy2(root / artifact, exe)
key = secrets.token_hex(32)


def run(args, token=None, code=0, with_key=True):
    env = os.environ.copy()
    env.pop("MACAROON_KEY_HEX", None)
    env.pop("MACAROON_TOKEN", None)
    if with_key:
        env["MACAROON_KEY_HEX"] = key
    if token:
        env["MACAROON_TOKEN"] = token
    result = subprocess.run([exe, *args.split()], env=env, capture_output=True, text=True, timeout=10)
    if result.returncode != code or result.stderr:
        raise RuntimeError(f"{args.split()[0]} returned {result.returncode}, expected {code}")
    return result.stdout.strip()


def expect(value, expected):
    if value != expected:
        raise AssertionError("Unexpected authorization decision")


parent = run("delegate export reports north GET,POST /reports 600 100")
child = run("attenuate GET /reports/7 300 40", parent, with_key=False)
expect(run("verify export reports north GET /reports/7 40", child), "ALLOW")
expect(run("verify export reports north POST /reports/8 100", parent), "ALLOW")
for args in ["north GET /reports/7 41", "north POST /reports/7 1", "south GET /reports/7 1",
             "north GET /reports/70 1", "north GET /reports/7/part 1"]:
    expect(run("verify export reports " + args, child, 1), "DENY")
run("attenuate GET /reports/7 30 41", child, 2, with_key=False)
run("delegate export reports north GET /reports 0 100", code=2)
print("Grant CLI OK: scoped issue, keyless attenuation, tenant, cost, verb and route")
