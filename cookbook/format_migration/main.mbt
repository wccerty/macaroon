///|
/// A stored V1 record serialized by libmacaroons, with a non-UTF-8 identifier.
let archived = b"MDAxNWxvY2F0aW9uIGFyY2hpdmUKMDAxM2lkZW50aWZpZXIg_wABCjAwMTVjaWQgYXJjaGl2ZSA9IDEyCjAwMmZzaWduYXR1cmUg0SZ1PcvkhuXzTPsm-9Hp7KpGmOy76MrNRx1xVqzKDSAK"

///|
fn check(m : @token.Macaroon) -> Unit raise @verifier.Denied {
  @verifier.verify(
    m,
    key=b"demo archive key",
    expected_identifier=b"\xff\x00\x01",
    exact=[b"archive = 12"],
  )
}

///|
/// Return the new record only after the original and both conversions verify.
fn migrate(record : Bytes) -> Bytes raise {
  let original = @codec.decode(record, max_bytes=4096)
  check(original)
  let binary = @codec.encode_v2(original)
  let from_binary = @codec.decode(binary, max_bytes=4096)
  guard from_binary == original else { fail("binary mismatch") }
  check(from_binary)
  let json = @codec.encode(from_binary, V2Json)
  let restored = @codec.decode(json, max_bytes=4096)
  guard restored == original else { fail("JSON mismatch") }
  check(restored)
  json
}

///|
fn main {
  ignore(migrate(archived)) catch {
    _ => abort("migration failed")
  }
  println("v1 -> v2 -> JSON verified")
  // A valid Base64 envelope with one changed signature byte.
  let damaged = archived[:archived.length() - 4].to_owned() + b"DSQK"
  let rejected = try {
    ignore(migrate(damaged))
    false
  } catch {
    @verifier.BadSignature => true
    _ => false
  }
  guard rejected else { abort("expected signature rejection") }
  println("tampered record denied")
}
