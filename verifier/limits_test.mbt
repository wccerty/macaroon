///|
test "work limit includes the root and failed matches even after success" {
  let root = @token.issue(key=b"root-key", identifier=b"r").third_party(
    key=b"k",
    identifier=b"d",
    nonce=Bytes::make(24, 1),
  )
  let good = root.prepare_for_request(@token.issue(key=b"k", identifier=b"d"))
  let bad : @token.Macaroon = { ..good, signature: b"", }
  let proofs = Array::make(4095, bad)
  proofs[0] = good
  // A proof with an unrelated CID is indexed but never authenticated.
  proofs.push({ ..bad, identifier: b"other", })
  assert_true(denied(root, proofs) is None)
  proofs.push(bad)
  assert_true(denied(root, proofs) is Some(WorkLimit))
}

///|
test "nested proofs share the work limit and cannot hide it behind an alternative" {
  let root = @token.issue(key=b"root-key", identifier=b"r").third_party(
    key=b"a",
    identifier=b"a",
    nonce=Bytes::make(24, 2),
  )
  let a = @token.issue(key=b"a", identifier=b"a")
  let nested = a.third_party(
    key=b"b",
    identifier=b"b",
    nonce=Bytes::make(24, 3),
  )
  let b = root.prepare_for_request(@token.issue(key=b"b", identifier=b"b"))
  let bad : @token.Macaroon = { ..b, signature: b"", }
  let proofs = Array::make(4092, bad)
  proofs.push(b)
  proofs.push(root.prepare_for_request(a))
  proofs.push(root.prepare_for_request(nested))
  assert_true(denied(root, proofs) is None)
  proofs.push(bad)
  assert_true(denied(root, proofs) is Some(WorkLimit))
}

///|
test "malformed signatures on caller-built tokens never reach predicates" {
  let root = @token.issue(key=b"root-key", identifier=b"r").third_party(
    key=b"k",
    identifier=b"d",
    nonce=Bytes::make(24, 4),
  )
  let proof = root.prepare_for_request(
    @token.issue(key=b"k", identifier=b"d").restrict(b"session"),
  )
  for n in [0, 31, 33] {
    let signature = Bytes::make(n, 0)
    let invalid : @token.Macaroon = { ..root, signature, }
    assert_true(denied(invalid, [proof]) is Some(BadSignature))
    let mut calls = 0
    assert_true(
      try {
        @verifier.verify(
          root,
          key=b"root-key",
          discharges=[{ ..proof, signature, }],
          general=_ => {
            calls += 1
            true
          },
        )
        false
      } catch {
        BadBinding => true
        _ => false
      },
    )
    assert_eq(calls, 0)
  }
}
