"""Black-box checks. Uses the built native CLI and an actual loopback HTTP server."""

from concurrent.futures import ThreadPoolExecutor
from http.client import HTTPConnection
import json
import os
from pathlib import Path
import secrets
import subprocess
import tempfile
import unittest
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parent
CLI = ROOT / "_build/bin" / ("macaroon.exe" if os.name == "nt" else "macaroon")
KEY, ADMIN = secrets.token_hex(32), secrets.token_hex(32)
SCOPE = ["invoice", "reports", "GET", "/reports/7"]


def environment():
    env = os.environ.copy()
    for name in ("MACAROON_TOKEN", "MACAROON_KEY_HEX", "REPORT_DATA", "REPORT_ADMIN_HEX"):
        env.pop(name, None)
    return env


def cli(*args, key=KEY, token=None, code=0, stdin=None):
    env = environment()
    if key is not None:
        env["MACAROON_KEY_HEX"] = key
    if token is not None:
        env["MACAROON_TOKEN"] = token
    child = subprocess.run(
        [CLI, *args], env=env, input=stdin, capture_output=True, timeout=15, encoding="utf8"
    )
    if child.returncode != code or child.stderr:
        raise AssertionError(f"{args[0]} returned {child.returncode}, expected {code}")
    if code and any(secret and secret in child.stdout for secret in (key, token)):
        raise AssertionError("unexpected credential in error output")
    return child.stdout.strip()


class NativeCLI(unittest.TestCase):
    def test_pipe_format_roundtrip_and_inspection(self):
        wire = cli("issue", *SCOPE, "600")
        self.assertIn("0.4.0", cli("--version", key=None))
        inspected = json.loads(cli("inspect", "--stdin", stdin=wire+"\n", key=None))
        self.assertFalse(inspected["verified"])
        self.assertEqual(inspected["conditions"], 5)
        self.assertEqual(inspected["identifier_hex"], b"invoice".hex())
        for fmt in ("json", "v1"):
            other = cli("convert", "v2", fmt, "--stdin", stdin=wire, key=None)
            self.assertEqual(cli("check", fmt, token=other, key=None), "VALID_FORMAT_ONLY")
            final = cli("convert", fmt, "v2", "--stdin", stdin=other, key=None)
            self.assertEqual(final, wire)
            self.assertEqual(cli("verify", *SCOPE, token=final), "ALLOW")
        cli("check", "json", token=wire, code=1)

    def test_json_decisions_and_invalid_input(self):
        wire = cli("issue", *SCOPE, "600")
        ok = json.loads(cli("--json", "verify", *SCOPE, "--stdin", stdin=wire, token="ignored"))
        self.assertEqual(ok, {"ok": True, "result": "ALLOW"})
        bad = json.loads(cli("verify", *SCOPE, "--json", token=wire, key=ADMIN, code=1))
        self.assertEqual(bad, {"ok": False, "result": "DENY"})
        self.assertFalse(json.loads(cli("--json", "check", "--stdin", stdin="", code=2))["ok"])
        cli("convert", "v2", "unknown", token=wire, code=2)
        cli("--stdin", "check", stdin="a" * 524545, code=2)

    def test_batch_preserves_order_and_enforces_limits(self):
        wire = cli("issue", *SCOPE, "600")
        args = ["batch-verify", *SCOPE, "--stdin"]
        result = json.loads(cli(*args, stdin=wire+"\nbad!\n"+wire+"\n", code=1))
        self.assertEqual([i["allow"] for i in result["results"]], [True, False, True])
        self.assertEqual([i["line"] for i in result["results"]], [1, 2, 3])
        self.assertEqual(result["denied"], 1)
        self.assertEqual(json.loads(cli(*args, stdin=(wire+"\n")*128))["allowed"], 128)
        cli(*args, stdin=(wire+"\n")*129, code=2)
        cli(*args, stdin=wire+"\n\n"+wire, code=2)

    def test_issue_verify_and_attenuate_offline(self):
        token = cli("issue", *SCOPE, "600")
        self.assertEqual(cli("verify", *SCOPE, token=token), "ALLOW")
        shorter = cli("shorten", "60", token=token, key=None)
        self.assertNotEqual(shorter, token)
        self.assertEqual(cli("verify", *SCOPE, token=shorter), "ALLOW")
        for i, value in enumerate(["other", "inventory", "DELETE", "/reports/8"]):
            target = SCOPE.copy()
            target[i] = value
            self.assertEqual(cli("verify", *target, token=shorter, code=1), "DENY")
        self.assertEqual(cli("verify", *SCOPE, key=ADMIN, token=token, code=1), "DENY")

    def test_input_and_exit_codes(self):
        self.assertIn("verify", cli("--help", key=None))
        cli("verify", *SCOPE, token=None, code=2)
        cli("issue", *SCOPE, "1", key=None, code=2)
        cli("issue", *SCOPE, "1", key="z" * 64, code=2)
        for ttl in ["0", "01", "-2", "3601", "1.5"]:
            cli("issue", *SCOPE, ttl, code=2)
        for wire in ["not_base64!", "Z" * 4097]:
            self.assertEqual(cli("verify", *SCOPE, token=wire, code=1), "DENY")


class Reports(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.folder.cleanup)
        # Test data deliberately differs from the example file.
        data = Path(cls.folder.name) / "orders.json"
        data.write_text(json.dumps([
            {"report": "7", "invoice": "A", "cents": "150"},
            {"report": "9", "invoice": "B", "cents": "3800"},
            {"report": "7", "invoice": "C", "cents": "702"},
        ]), encoding="utf8")
        env = dict(environment(), PORT="0", REPORT_ADMIN_HEX=ADMIN,
                   MACAROON_KEY_HEX=KEY, REPORT_DATA=str(data))
        cls.server = subprocess.Popen(
            ["node", "server.mjs"], cwd=ROOT, env=env, stdout=subprocess.PIPE, text=True
        )
        cls.addClassCleanup(cls.stop)
        url = urlsplit(cls.server.stdout.readline().strip())
        if url.hostname != "127.0.0.1" or not url.port:
            raise RuntimeError("Report server failed to start")
        cls.port = url.port

    @classmethod
    def stop(cls):
        cls.server.terminate()
        try:
            cls.server.wait(timeout=5)
        except subprocess.TimeoutExpired:
            cls.server.kill()
            cls.server.wait()
        cls.server.stdout.close()

    def request(self, method, path, token=None, headers=()):
        conn = HTTPConnection("127.0.0.1", self.port, timeout=10)
        try:
            conn.putrequest(method, path)
            if token:
                conn.putheader("Authorization", "Bearer " + token)
            for name, value in headers:
                conn.putheader(name, value)
            conn.endheaders()
            res = conn.getresponse()
            self.assertEqual(res.getheader("Cache-Control"), "no-store")
            payload = json.loads(res.read())
            if res.status >= 400:
                self.assertEqual(set(payload), {"error"})
            return res.status, payload
        finally:
            conn.close()

    def share(self, report="7", reads=1):
        status, body = self.request("POST", f"/reports/{report}/shares", ADMIN,
                                    [("X-Max-Reads", str(reads))])
        self.assertEqual(status, 201)
        self.assertEqual(body["max_reads"], reads)
        return body["id"], body["token"]

    def test_scope_receipt_and_remaining_uses(self):
        grant, token = self.share(reads=2)
        receipt = f"/reports/7/shares/{grant}"
        self.assertEqual(cli("verify", grant, *SCOPE[1:], token=token), "ALLOW")
        self.assertEqual(self.request("GET", "/reports/9", token)[0], 403)
        self.assertEqual(self.request("DELETE", "/reports/7", token)[0], 405)
        self.assertEqual(self.request("GET", receipt, token)[0], 403)
        self.assertEqual(self.request("DELETE", receipt, token)[0], 403)
        self.assertEqual(self.request("GET", receipt, ADMIN)[1]["remaining"], 2)
        short = cli("shorten", "60", key=None, token=token)
        self.assertEqual(self.request("GET", "/reports/7", short),
                         (200, {"report": "7", "invoices": 2, "total_cents": 852, "remaining": 1}))
        self.assertEqual(self.request("GET", receipt, ADMIN)[1]["remaining"], 1)
        self.assertEqual(self.request("GET", "/reports/7", token)[1]["remaining"], 0)
        self.assertEqual(self.request("GET", "/reports/7", short)[0], 403)

    def test_revocation_and_unknown_grants(self):
        grant, token = self.share()
        receipt = f"/reports/7/shares/{grant}"
        self.assertEqual(self.request("DELETE", receipt.replace("/7/", "/9/"), ADMIN)[0], 404)
        self.assertEqual(self.request("DELETE", receipt, ADMIN), (200, {"revoked": True}))
        self.assertEqual(self.request("GET", receipt, ADMIN)[0], 404)
        self.assertEqual(self.request("GET", "/reports/7", token)[0], 403)
        # An offline decision cannot see stateful revocation or enrollment.
        self.assertEqual(cli("verify", grant, *SCOPE[1:], token=token), "ALLOW")
        other = cli("issue", *SCOPE, "60")
        self.assertEqual(self.request("GET", "/reports/7", other)[0], 403)

    def test_parallel_redemption(self):
        _, token = self.share(report="9")
        with ThreadPoolExecutor(max_workers=6) as pool:
            results = list(pool.map(lambda _: self.request("GET", "/reports/9", token), range(6)))
        self.assertEqual(sorted(status for status, _ in results), [200] + [403] * 5)
        self.assertEqual(next(b for s, b in results if s == 200)["total_cents"], 3800)

    def test_bad_headers_and_routes(self):
        self.assertEqual(self.request("GET", "/reports/7")[0], 401)
        self.assertEqual(self.request("GET", "/reports/7", "bad")[0], 403)
        self.assertEqual(self.request("POST", "/reports/7/shares")[0], 403)
        for path in ["/reports/07", "/reports/%37", "/reports/7?x=1", "/reports/7/", "/reports/8"]:
            self.assertEqual(self.request("GET", path)[0], 404)
        for headers in [
            [("X-Max-Reads", "101")], [("X-TTL-Seconds", "0")],
            [("Authorization", "Bearer other")], [("X-Max-Reads", "1"), ("X-Max-Reads", "2")],
        ]:
            self.assertEqual(self.request("POST", "/reports/7/shares", ADMIN, headers)[0], 400)

    def test_server_rejects_invalid_configuration(self):
        for bad_admin in [KEY, "", "not-hex"]:
            p = subprocess.run(["node", "server.mjs"], cwd=ROOT, capture_output=True,
                               timeout=8, env=dict(environment(), PORT="0",
                                                  REPORT_ADMIN_HEX=bad_admin, MACAROON_KEY_HEX=KEY))
            self.assertNotEqual(p.returncode, 0)
            self.assertNotIn(KEY.encode(), p.stderr)


if __name__ == "__main__":
    unittest.main(verbosity=2)
