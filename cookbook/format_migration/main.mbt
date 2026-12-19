///|
fn migrate() -> Unit raise {
  let key = b"demo archive key"
  let old = @token.issue(key~, identifier=b"\xff\x00\x01").restrict(
    b"archive = 12",
  )
  // Each archive record has a byte budget and can be in any supported format.
  let legacy = @codec.encode(old, V1)
  let binary = @codec.encode(@codec.decode(legacy, max_bytes=4096), V2)
  let json = @codec.encode(@codec.decode(binary, max_bytes=4096), V2Json)
  let restored = @codec.decode(json, max_bytes=4096)
  guard old == restored else { fail("wire mismatch") }
  @verifier.verify(restored, key~, general=condition => {
    condition == b"archive = 12"
  })
  println("v1 -> v2 -> JSON verified")
}

///|
fn main {
  migrate() catch {
    _ => abort("migration failed")
  }
}
