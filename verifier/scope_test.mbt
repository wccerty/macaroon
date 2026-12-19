///|
test "a trusted root identifier distinguishes two valid grants under one key" {
  let key = b"reports"
  let first = @token.issue(key~, identifier=b"report-1").restrict(b"read")
  let other = @token.issue(key~, identifier=b"report-2").restrict(b"read")
  @verifier.verify(first, key~, expected_identifier=b"report-1", exact=[b"read"])
  @verifier.verify(other, key~, exact=[b"read"])
  let mut calls = 0
  assert_true(
    try {
      @verifier.verify(other, key~, expected_identifier=b"report-1", general=_ => {
        calls += 1
        true
      })
      false
    } catch {
      WrongIdentifier => true
      _ => false
    },
  )
  assert_eq(calls, 0)
  let forged : @token.Macaroon = { ..other, identifier: b"report-1", }
  assert_true(
    try {
      @verifier.verify(forged, key~, expected_identifier=b"report-1", general=_ => {
        calls += 1
        true
      })
      false
    } catch {
      BadSignature => true
      _ => false
    },
  )
  assert_eq(calls, 0)
}

///|
test "root identity is independent of discharge CID and untrusted location hints" {
  let key = b"service"
  let id = b"\x00\xff"
  let root = @token.issue(key~, identifier=id, location=b"old").third_party(
    key=b"auth",
    identifier=b"mfa",
    location=b"old",
    nonce=Bytes::make(24, 8),
  )
  let proof = root.prepare_for_request(
    @token.issue(key=b"auth", identifier=b"mfa"),
  )
  let moved : @token.Macaroon = {
    ..root,
    location: Some(b"new"),
    caveats: [{ ..root.caveats[0], location: None, }],
  }
  @verifier.verify(moved, key~, expected_identifier=id, discharges=[proof])
  assert_true(
    try {
      @verifier.verify(moved, key~, expected_identifier=b"new", discharges=[
        proof,
      ])
      false
    } catch {
      WrongIdentifier => true
      _ => false
    },
  )
}

///|
test "invalid proof cannot invoke predicates or mask a valid alternative" {
  let key = b"service"
  let root = @token.issue(key~, identifier=b"r").third_party(
    key=b"k",
    identifier=b"d",
    nonce=Bytes::make(24, 9),
  )
  let d = @token.issue(key=b"k", identifier=b"d")
  let invalid = d.restrict(b"unbound")
  let valid = root.prepare_for_request(d.restrict(b"bound"))
  for discharges in [[invalid, valid], [valid, invalid]] {
    let checked : Array[Bytes] = []
    @verifier.verify(root, key~, discharges~, general=x => {
      checked.push(x)
      true
    })
    assert_true(checked == [b"bound"])
  }
}

///|
test "verification snapshots caller-owned facts and discharge arrays" {
  let key = b"service"
  let root = @token.issue(key~, identifier=b"r")
    .restrict(b"start")
    .restrict(b"trusted")
    .third_party(key=b"k", identifier=b"d", nonce=Bytes::make(24, 10))
  let proof = root.prepare_for_request(@token.issue(key=b"k", identifier=b"d"))
  let exact = [b"trusted", b"trusted"]
  let discharges = [proof]
  @verifier.verify(root, key~, exact~, discharges~, general=x => {
    exact.clear()
    discharges.clear()
    x == b"start"
  })
}
