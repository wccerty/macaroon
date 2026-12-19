///|
fn migrate() -> Unit raise {
  let key = b"demo archive key"
  let old = @token.issue(key~, identifier=b"\xff\x00\x01").restrict(
    b"archive = 12",
  )
  let legacy = @codec.encode_v1(old)
  let binary = @codec.encode_v2(@codec.decode_v1(legacy))
  let json = @codec.encode_json(@codec.decode_v2(binary))
  let restored = @codec.decode_json(json)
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
