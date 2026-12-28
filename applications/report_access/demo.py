"""Run an owner/recipient exchange locally with temporary secrets and sample data."""

from http.client import HTTPConnection
import json
import os
from pathlib import Path
import secrets
import subprocess
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parent


def request(port, method, path, bearer, expected, **headers):
    conn = HTTPConnection("127.0.0.1", port, timeout=10)
    try:
        headers["Authorization"] = "Bearer " + bearer
        conn.request(method, path, headers=headers)
        response = conn.getresponse()
        data = json.loads(response.read())
        if response.status != expected:
            raise RuntimeError(f"Expected {expected}, received {response.status}")
        return data
    finally:
        conn.close()


def demonstrate(port, owner):
    path = "/reports/7"
    share = request(port, "POST", path + "/shares", owner, 201,
                    **{"X-TTL-Seconds": "300", "X-Max-Reads": "2"})
    receipt = path + "/shares/" + share["id"]
    print("Created share with", share["max_reads"], "reads")
    try:
        report = request(port, "GET", path, share["token"], 200)
        print("Recipient read", report)
        record = request(port, "GET", receipt, owner, 200)
        print("Owner sees", record["remaining"], "read left")
    finally:
        request(port, "DELETE", receipt, owner, 200)
    request(port, "GET", path, share["token"], 403)
    print("After revocation: HTTP 403")


if __name__ == "__main__":
    admin = secrets.token_hex(32)
    env = dict(os.environ, PORT="0", MACAROON_KEY_HEX=secrets.token_hex(32),
               REPORT_ADMIN_HEX=admin, REPORT_DATA=str(ROOT / "sales.json"))
    env.pop("MACAROON_TOKEN", None)
    with subprocess.Popen(["node", "server.mjs"], cwd=ROOT, env=env,
                          stdout=subprocess.PIPE, text=True) as server:
        try:
            address = urlsplit(server.stdout.readline().strip())
            if address.hostname != "127.0.0.1" or not address.port:
                raise RuntimeError("Report server failed to start")
            demonstrate(address.port, admin)
        finally:
            server.terminate()
