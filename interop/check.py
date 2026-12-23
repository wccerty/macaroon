"""Exchange fresh demo tokens with MoonBit. Do not pass production credentials."""

import subprocess
from pathlib import Path

from pymacaroons import MACAROON_V1, MACAROON_V2, Macaroon, Verifier
from pymacaroons.exceptions import MacaroonVerificationFailedException
from pymacaroons.serializers import JsonSerializer


ROOT = Path(__file__).resolve().parents[1]
FACTS = ("audience = reports", "method = GET", "path = /reports/7",
         "time >= 100", "time < 200")


def verify(root, proof, now):
    verifier = Verifier()
    for condition in FACTS:
        verifier.satisfy_exact(condition)
    if now < 150:
        verifier.satisfy_exact("time < 150")
    try:
        return verifier.verify(root, "root-demo", [proof])
    except MacaroonVerificationFailedException:
        return False


def exchange(kind):
    version = MACAROON_V1 if kind == "v1" else MACAROON_V2
    serializer = JsonSerializer() if kind == "json" else None
    root = Macaroon("reports", "report-7", "root-demo", version=version)
    for condition in FACTS:
        root.add_first_party_caveat(condition)
    root.add_third_party_caveat("auth", "shared-demo", "challenge")
    proof = Macaroon("auth", "challenge", "shared-demo", version=version)
    proof.add_first_party_caveat("time < 150")
    inputs = (root, root.prepare_for_request(proof), proof)
    wires = [m.serialize(serializer) for m in inputs]
    result = subprocess.run(
        ["moon", "run", "interop", "--", kind, *wires],
        cwd=ROOT, check=True, stdout=subprocess.PIPE, encoding="utf-8", timeout=120,
    )
    grant, bound, plain = [
        Macaroon.deserialize(line, serializer) for line in result.stdout.splitlines()
    ]
    if grant.identifier_bytes != b"report-7" or grant.signature == root.signature:
        raise AssertionError(f"{kind}: expected a newly issued report grant")
    if [c.caveat_id_bytes for c in grant.caveats] != [
        *(s.encode("ascii") for s in FACTS), b"challenge"
    ]:
        raise AssertionError(f"{kind}: unexpected caveat order or content")
    if any(m.version != version for m in (grant, bound, plain)):
        raise AssertionError(f"{kind}: wrong wire version")
    outcomes = (
        verify(grant, bound, 149),
        verify(grant, plain, 149),
        verify(grant, inputs[1], 149),
        verify(grant, bound, 150),
    )
    if outcomes != (True, False, False, False):
        raise AssertionError(f"{kind}: unexpected results {outcomes}")
    print(f"{kind}: Python <-> MoonBit OK (bound, unbound, wrong root, expired)")


if __name__ == "__main__":
    for name in ("v1", "v2", "json"):
        exchange(name)
