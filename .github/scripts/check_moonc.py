"""Enforce the December competition's compiler floor using moonc, not moon."""

import re
import subprocess


def supported(version: str) -> bool:
    # Build metadata does not affect release ordering. Compare RC numbers as integers.
    match = re.fullmatch(
        r"v?(\d+)\.(\d+)\.(\d+)(?:-rc(\d+))?(?:\+[0-9A-Za-z.-]+)?", version
    )
    if not match:
        return False
    release = tuple(int(n) for n in match.groups()[:3])
    if release != (1, 0, 0):
        return release > (1, 0, 0)
    return match[4] is None or int(match[4]) >= 3


if __name__ == "__main__":
    output = subprocess.check_output(["moonc", "-v"], text=True, stderr=subprocess.STDOUT)
    version = output.strip().removeprefix("moonc ").split(maxsplit=1)
    version = version[0] if version else ""
    if not supported(version):
        raise SystemExit(f"Expected moonc >= 1.0.0-rc3, got {output.strip()!r}")
    print(f"moonc {version} meets the 1.0.0-rc3 requirement")
