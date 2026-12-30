"""Check cookbook output and the packaged API examples on all CI hosts."""

import argparse
import re
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile


ROOT = Path(__file__).resolve().parents[2]
RECIPES = {
    "cookbook/readonly_attenuation": ["GET allowed", "DELETE denied", "other report denied"],
    "cookbook/third_party_auth": ["unbound denied", "wrong root denied", "other session denied", "bound allowed"],
    "cookbook/format_migration": ["v1 -> v2 -> JSON verified", "tampered record denied"],
    "cookbook/timed_share": ["before start denied", "at start allowed", "other service denied", "at expiry denied"],
    "delegation/example": [
        "100 rows allowed", "101 rows denied", "mixed folders denied",
        "other tenant denied", "expired grant denied",
    ],
}


def check_recipes():
    for name, expected in RECIPES.items():
        output = subprocess.check_output(
            ["moon", "run", name], cwd=ROOT, encoding="utf-8"
        )
        # Accept LF and CRLF while preserving the exact line content and order.
        if output.splitlines() != expected:
            raise ValueError(f"{name}: expected {expected!r}, got {output.splitlines()!r}")
        print(f"{name}: {len(expected)} lines OK")


def examples(path):
    text = Path(path).read_text(encoding="utf-8")
    return re.findall(r"^```moonbit\n(.*?)^```$", text, re.MULTILINE | re.DOTALL)


def create_consumer(workspace, source, *, registry=False):
    module = (source / "moon.mod").read_text(encoding="utf-8")
    version = re.search(r'^version\s*=\s*"([^"]+)"', module, re.MULTILINE)[1]
    consumer = workspace / "consumer"
    consumer.mkdir()
    if not registry:
        (workspace / "moon.work").write_text('members = ["./src", "./consumer"]\n', encoding="utf-8")
    (consumer / "moon.mod").write_text(
        'name = "example/consumer"\n\n'
        f'import {{ "wccerty/macaroon@{version}", }}\n',
        encoding="utf-8",
    )
    imports, read_report = examples(source / "README.md")[:2]
    timed_report = examples(source / "docs/api.md")[0]
    if 'test "read report 7"' not in read_report or 'test "timed report"' not in timed_report:
        raise ValueError("Expected both report examples in the packaged documentation")
    (consumer / "moon.pkg").write_text(
        imports + '\nimport { "wccerty/macaroon/codec", "wccerty/macaroon/policy", } for "test"\n',
        encoding="utf-8",
    )
    (consumer / "report_test.mbt").write_text(read_report + "\n" + timed_report, encoding="utf-8")
    quota = consumer / "quota"
    quota.mkdir()
    quota_imports, shared = examples(source / "state/README.md")
    if 'test "shared export quota"' not in shared:
        raise ValueError("Expected a runnable state and delegation example")
    (quota / "moon.pkg").write_text(quota_imports, encoding="utf-8")
    (quota / "quota_test.mbt").write_text(shared, encoding="utf-8")
    if registry:
        subprocess.run(["moon", "update"], cwd=consumer, check=True)
        tree = subprocess.check_output(["moon", "tree"], cwd=consumer)
        # Moon emits UTF-8 tree glyphs even when the runner uses cp1252.
        sys.stdout.buffer.write(tree)
        sys.stdout.buffer.flush()
        expected = f"wccerty/macaroon@{version}".encode()
        if not any(line.split()[-1:] == [expected] for line in tree.splitlines()):
            raise ValueError(f"Expected published {expected!r}")
    subprocess.run(["moon", "check", "--target", "all", "--deny-warn"], cwd=consumer, check=True)
    subprocess.run(["moon", "test", "--target", "all"], cwd=consumer, check=True)


def check_package():
    required = (
        "moon.mod", "LICENSE", "README.md", "THIRD_PARTY.md", "docs/api.md",
        "docs/wire-formats.md", "docs/benchmarks.md", "policy/moon.pkg",
        "CHANGELOG.md", "delegation/moon.pkg", "delegation/README.md",
        "delegation/example/main.mbt", "state/moon.pkg", "state/README.md",
        "state/wire_test.mbt", "state/store.mbt",
    )
    with TemporaryDirectory(prefix="macaroon-") as temp:
        workspace = Path(temp)
        build = workspace / "build"
        source = workspace / "src"
        subprocess.run(
            ["moon", "package", "--list", "--target-dir", build], cwd=ROOT, check=True
        )
        archive, = (build / "publish").glob("*.zip")
        with ZipFile(archive) as package:
            package.extractall(source)
        if (source / "interop").exists():
            raise ValueError("The test-only interop directory was packaged")
        if (source / "applications").exists():
            raise ValueError("The independent applications directory was packaged")
        for directory in ("state/cli", "state/check_cli.py", "playground"):
            if (source / directory).exists():
                raise ValueError(f"Source-only directory was packaged: {directory}")
        if (source / ".github").exists():
            raise ValueError("GitHub-only files were packaged")
        if (source / "README.md").read_bytes() != (ROOT / "README.md").read_bytes():
            raise ValueError("Expected the library README in the published module")
        for name in required:
            path = source / name
            if not path.is_file() or not path.stat().st_size:
                raise ValueError(f"Missing or empty packaged file: {name}")
        # Exercise the module alone before adding the external consumer.
        subprocess.run(["moon", "check", "--deny-warn"], cwd=source, check=True)
        subprocess.run(["moon", "test"], cwd=source, check=True)
        create_consumer(workspace, source)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("check", choices=["recipes", "package", "registry"])
    mode = parser.parse_args().check
    if mode == "recipes":
        check_recipes()
    elif mode == "registry":
        with TemporaryDirectory(prefix="macaroon-registry-") as temp:
            create_consumer(Path(temp), ROOT, registry=True)
    else:
        check_package()
