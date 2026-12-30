// Only the byte bridge crosses the Wasm boundary. The engine owns all grants.
export async function engine(bytes) {
  const { instance } = await WebAssembly.instantiate(bytes, {});
  const { feed, run, read } = instance.exports;
  const encoder = new TextEncoder();
  const decoder = new TextDecoder("utf-8", { fatal: true });
  return function command(action, fields = {}) {
    const input = { seed: "", now: 0, tenant: "north", verb: "GET",
      path: "/reports/sales", units: 40, limit: 60, ...fields, action };
    for (const b of encoder.encode(JSON.stringify(input))) feed(b);
    const n = run();
    if (n < 1 || n > 8192) throw new Error("Invalid response size");
    const response = Uint8Array.from({ length: n }, (_, i) => read(i));
    return JSON.parse(decoder.decode(response));
  };
}
