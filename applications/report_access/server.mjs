// Loopback-only transport. All report data, grant state and decisions live in MoonBit.
import { randomBytes, timingSafeEqual } from "node:crypto";
import { readFileSync, statSync } from "node:fs";
import { createServer } from "node:http";
import { createService, handle } from "./_build/bin/access.mjs";

const key = process.env.MACAROON_KEY_HEX ?? "";
const owner = process.env.REPORT_ADMIN_HEX ?? "";
const port = process.env.PORT ?? "8080";
const hex = /^[0-9a-fA-F]{64}$/;
if (!hex.test(key) || !hex.test(owner) || key.toLowerCase() === owner.toLowerCase()) {
  throw new Error("Set distinct 32-byte hex MACAROON_KEY_HEX and REPORT_ADMIN_HEX");
}
if (!/^\d{1,5}$/.test(port) || Number(port) > 65535) throw new Error("Invalid PORT");
const file = process.env.REPORT_DATA ?? new URL("./sales.json", import.meta.url);
if (statSync(file).size > 1048576) throw new Error("Report file exceeds 1 MiB");
const service = createService(key, readFileSync(file, "utf8"));
if (service == null) throw new Error("Invalid report catalog");

function send(res, status, body) {
  res.writeHead(status, {
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-store",
    "X-Content-Type-Options": "nosniff",
  });
  res.end(JSON.stringify(body));
}

const server = createServer({ maxHeaderSize: 8192 }, (req, res) => {
  const h = req.headersDistinct;
  // This protocol has no request bodies. Never merge duplicate credentials.
  if (h["transfer-encoding"] || (h["content-length"] && h["content-length"][0] !== "0")
      || ["authorization", "x-ttl-seconds", "x-max-reads"].some(k => h[k]?.length > 1)) {
    req.resume();
    return send(res, 400, { error: "invalid_request" });
  }
  const auth = h.authorization?.[0] ?? "";
  const token = /^Bearer ([A-Za-z0-9_-]+)$/.exec(auth)?.[1] ?? "";
  if (auth && !token) return send(res, 400, { error: "invalid_request" });
  const admin = hex.test(token) && timingSafeEqual(Buffer.from(token), Buffer.from(owner));
  try {
    // Keep the raw target: URL normalization must not turn an alias into a valid route.
    const result = handle(
      service, req.method, req.url, admin, admin ? "" : token,
      h["x-ttl-seconds"]?.[0] ?? "300", h["x-max-reads"]?.[0] ?? "1",
      admin && req.method === "POST" ? randomBytes(16).toString("hex") : "",
      BigInt(Math.floor(Date.now() / 1000)),
    );
    const { status, body } = JSON.parse(result);
    send(res, status, body);
  } catch {
    send(res, 500, { error: "internal_error" });
  }
});
server.listen(Number(port), "127.0.0.1", () => {
  console.log("http://127.0.0.1:" + server.address().port);
});
