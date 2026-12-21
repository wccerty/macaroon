///|
fn flip(value : Bytes, offset : Int32) -> Bytes {
  Bytes::makei(value.length(), i => {
    if i == offset {
      value[i] ^ 1
    } else {
      value[i]
    }
  })
}

///|
test "deleting, inserting or reordering a satisfied condition breaks the chain" {
  let m = @token.issue(key=b"root-key", identifier=b"r")
    .restrict(b"first")
    .restrict(b"second")
  let a = m.caveats[0]
  let b = m.caveats[1]
  let facts = [b"first", b"second"]
  @verifier.verify(m, key=b"root-key", exact=facts)
  let changes : Array[ReadOnlyArray[@token.Caveat]] = [
    [],
    [a],
    [b],
    [b, a],
    [a, a, b],
    [b, a, b],
    [a, b, a],
  ]
  for caveats in changes {
    assert_true(denied({ ..m, caveats, }, [], facts~) is Some(BadSignature))
  }
}

///|
test "a byte change anywhere in the signed fields is rejected before any predicate" {
  let root = @token.issue(key=b"root-key", identifier=b"report")
    .restrict(b"read")
    .third_party(
      key=b"k",
      identifier=b"challenge",
      location=b"mfa",
      nonce=Bytes::make(24, 8),
    )
  let proof = root.prepare_for_request(
    @token.issue(key=b"k", identifier=b"challenge"),
  )
  let first = root.caveats[0]
  let third = root.caveats[1]
  guard third.vid is Some(vid) else { fail("VID missing") }
  let mut calls = 0
  fn bad(m : @token.Macaroon) -> Bool {
    try {
      @verifier.verify(
        m,
        key=b"root-key",
        general=_ => {
          calls += 1
          true
        },
        discharges=[proof],
      )
      false
    } catch {
      BadSignature => true
      _ => false
    }
  }
  for i in 0..<root.identifier.length() {
    assert_true(bad({ ..root, identifier: flip(root.identifier, i), }))
  }
  for i in 0..<first.identifier.length() {
    assert_true(
      bad({
        ..root,
        caveats: [{ ..first, identifier: flip(first.identifier, i), }, third],
      }),
    )
  }
  for i in 0..<third.identifier.length() {
    assert_true(
      bad({
        ..root,
        caveats: [first, { ..third, identifier: flip(third.identifier, i), }],
      }),
    )
  }
  for i in 0..<vid.length() {
    assert_true(
      bad({ ..root, caveats: [first, { ..third, vid: Some(flip(vid, i)), }], }),
    )
  }
  for i in 0..<32 {
    assert_true(bad({ ..root, signature: flip(root.signature, i), }))
    assert_true(
      denied(root, [{ ..proof, signature: flip(proof.signature, i), }], facts=[
        b"read",
      ])
      is Some(BadBinding),
    )
  }
  assert_eq(calls, 0)
}

///|
test "a trusted routing policy checks root location, CL and discharge location byte for byte" {
  let root = @token.issue(location=b"files", key=b"root-key", identifier=b"r").third_party(
    key=b"k",
    identifier=b"cid",
    location=b"auth",
    nonce=Bytes::make(24, 3),
  )
  let proof = root.prepare_for_request(
    @token.issue(location=b"mfa", key=b"k", identifier=b"cid"),
  )
  let c = root.caveats[0]
  fn trusted(m : @token.Macaroon) -> Bool {
    if m.identifier == b"r" {
      m.location == Some(b"files") &&
      m.caveats.length() == 1 &&
      m.caveats[0].location == Some(b"auth")
    } else {
      m.identifier == b"cid" && m.location == Some(b"mfa")
    }
  }
  fn rejected(m : @token.Macaroon, d : @token.Macaroon) -> Bool {
    try {
      @verifier.verify(
        m,
        key=b"root-key",
        discharges=[d],
        check_locations=trusted,
      )
      false
    } catch {
      WrongLocation => true
      _ => false
    }
  }
  @verifier.verify(
    root,
    key=b"root-key",
    discharges=[proof],
    check_locations=trusted,
  )
  for i in 0..<5 {
    assert_true(rejected({ ..root, location: Some(flip(b"files", i)), }, proof))
  }
  for i in 0..<4 {
    assert_true(
      rejected(
        { ..root, caveats: [{ ..c, location: Some(flip(b"auth", i)), }], },
        proof,
      ),
    )
  }
  for i in 0..<3 {
    assert_true(rejected(root, { ..proof, location: Some(flip(b"mfa", i)), }))
  }
  assert_true(rejected({ ..root, location: None, }, proof))
  assert_true(rejected({ ..root, caveats: [{ ..c, location: None, }], }, proof))
  assert_true(rejected(root, { ..proof, location: None, }))
}

///|
test "a two-party A to B to A cycle cannot discharge itself" {
  let root = @token.issue(key=b"root-key", identifier=b"r").third_party(
    key=b"ka",
    identifier=b"A",
    nonce=Bytes::make(24, 1),
  )
  let a = @token.issue(key=b"ka", identifier=b"A").third_party(
    key=b"kb",
    identifier=b"B",
    nonce=Bytes::make(24, 2),
  )
  let b = @token.issue(key=b"kb", identifier=b"B").third_party(
    key=b"ka",
    identifier=b"A",
    nonce=Bytes::make(24, 3),
  )
  let proofs = [root.prepare_for_request(a), root.prepare_for_request(b)]
  assert_true(denied(root, proofs) is Some(Cycle))
}
