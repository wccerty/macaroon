///|
fn duplicate_bytes(value : Bytes) -> Bytes {
  Bytes::makei(value.length(), i => value[i])
}

///|
/// Snapshot the contents, including nested byte strings, independently of the source.
fn snapshot(m : @token.Macaroon) -> @token.Macaroon {
  {
    identifier: duplicate_bytes(m.identifier),
    location: m.location.map(duplicate_bytes),
    signature: duplicate_bytes(m.signature),
    caveats: m.caveats.map(c => @token.Caveat::{
      identifier: duplicate_bytes(c.identifier),
      location: c.location.map(duplicate_bytes),
      vid: c.vid.map(duplicate_bytes),
    }),
  }
}

///|
test "restrict leaves existing third-party conditions and signature intact" {
  let m = @token.issue(location=b"shop", identifier=b"ticket", key=b"k").third_party(
    key=b"k2",
    identifier=b"cid",
    location=b"auth",
    nonce=Bytes::make(24, 3),
  )
  let before = snapshot(m)
  let n = m.restrict(b"read")
  assert_true(m == before)
  assert_eq(m.caveats.length(), 1)
  assert_eq(n.caveats.length(), 2)
  assert_true(m.caveats[0] == n.caveats[0] && n.signature != m.signature)
}

///|
test "third_party preserves the input on success and on nonce validation failure" {
  let m = @token.issue(location=b"shop", identifier=b"order", key=b"root").restrict(
    b"read",
  )
  let before = snapshot(m)
  let n = m.third_party(
    key=b"k",
    identifier=b"cid",
    location=b"auth",
    nonce=Bytes::make(24, 4),
  )
  assert_true(m == before)
  assert_eq(m.caveats.length(), 1)
  assert_eq(n.caveats.length(), 2)
  assert_true(m.caveats[0] == n.caveats[0] && n.signature != m.signature)
  assert_true(
    try {
      ignore(m.third_party(key=b"k", identifier=b"cid", nonce=b""))
      false
    } catch {
      InvalidNonceLength => true
      _ => false
    },
  )
  assert_true(m == before)
}

///|
test "prepare_for_request changes only the returned proof signature" {
  let root = @token.issue(key=b"root", location=b"shop", identifier=b"id").third_party(
    key=b"k",
    identifier=b"cid",
    location=b"auth",
    nonce=Bytes::make(24, 5),
  )
  let d = @token.issue(key=b"k", location=b"auth", identifier=b"cid").restrict(
    b"fresh",
  )
  let r0 = snapshot(root)
  let d0 = snapshot(d)
  let prepared = root.prepare_for_request(d)
  assert_true(root == r0 && d == d0)
  assert_true(prepared.signature != d0.signature)
  let restored : @token.Macaroon = { ..prepared, signature: d0.signature, }
  assert_true(restored == d0)
  assert_true(root.prepare_for_request(d) == prepared)
}
