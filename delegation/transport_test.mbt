///|
test "canonical condition and wire round trips across v1, v2 and JSON" {
  let original = issue(base)
  assert_true(
    original.caveats[0].identifier ==
    b"grant-v1 warehouse north GET,POST tree /reports 100 200 10",
  )
  let narrower = {
    ..base,
    methods: ["GET"],
    resource: Exact("/reports/7"),
    max_units: 4L,
  }
  let child = @delegation.attenuate(original, scope=narrower)
  for format in [@codec.V1, V2, V2Json] {
    let wire = @codec.encode(child, format)
    @delegation.authorize_wire(
      wire,
      key=b"demo",
      expected_identifier=b"grant",
      request=trusted,
    )
    assert_true(@delegation.inspect_unverified(@codec.decode(wire)) == narrower)
    assert_true(
      try {
        @delegation.authorize_wire(
          wire,
          key=b"demo",
          expected_identifier=b"grant",
          request={ ..trusted, operations: [{ ..single, units: 5L, }], },
        )
        false
      } catch {
        Denied(Unsatisfied(1)) => true
        _ => false
      },
    )
  }
}

///|
test "reject malformed, unrecognized or noncanonical first-party conditions" {
  let root = issue(base)
  for
    invalid in [
      b"",
      b"other",
      b"\xff",
      b"grant-v2 warehouse north GET tree /reports 100 200 10",
      b"grant-v1 warehouse north GET tree /reports 100 200 10 ",
      b"grant-v1 warehouse north GET tree /reports 100 200 +10",
      b"grant-v1 warehouse north GET tree /reports 100 200 010",
      b"grant-v1 warehouse north GET tree /reports 100 200 9223372036854775808",
      b"grant-v1 warehouse north GET tree /reports 100 200 18446744073709551617",
      b"grant-v1 warehouse north GET,DELETE tree /reports 100 200 10",
      b"grant-v1 warehouse north GET,,POST tree /reports 100 200 10",
      b"grant-v1 warehouse north A,B,C,D,E,F,G,H,I,J,K,L,M,N,O,P,Q tree /reports 100 200 10",
      b"grant-v1 warehouse north GET pattern /reports 100 200 10",
      b"grant-v1 warehouse north GET tree /reports 100 100 10",
      Bytes::make(1025, 65),
    ] {
    let child = root.restrict(invalid)
    assert_true(decision(child, trusted) is Some(Denied(Unsatisfied(1))))
    assert_true(
      try {
        ignore(@delegation.inspect_unverified(child))
        false
      } catch {
        InvalidCondition(1) => true
        _ => false
      },
    )
  }
}

///|
test "identities, location checks and verification precede authorization" {
  let root = issue(base)
  assert_true(
    try {
      @delegation.authorize(
        root,
        key=b"demo",
        expected_identifier=b"",
        request=trusted,
      )
      false
    } catch {
      InvalidIdentity => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(@delegation.issue(key=b"", identifier=b"id", scope=base))
      false
    } catch {
      InvalidIdentity => true
      _ => false
    },
  )
  assert_true(
    try {
      @delegation.authorize(
        root,
        key=b"demo",
        expected_identifier=b"other",
        request=trusted,
      )
      false
    } catch {
      Denied(WrongIdentifier) => true
      _ => false
    },
  )
  assert_true(
    try {
      @delegation.authorize(
        root,
        key=b"demo",
        expected_identifier=b"grant",
        request=trusted,
        check_locations=_ => false,
      )
      false
    } catch {
      Denied(WrongLocation) => true
      _ => false
    },
  )
  let invalid = { ..root, signature: b"", }
  assert_true(@delegation.inspect_unverified(invalid) == base)
  assert_true(decision(invalid, trusted) is Some(Denied(BadSignature)))
  let unscoped = @token.issue(key=b"demo", identifier=b"grant")
  assert_true(decision(unscoped, trusted) is Some(MissingScope))
  assert_true(
    try {
      ignore(@delegation.attenuate(unscoped, scope=base))
      false
    } catch {
      MissingScope => true
      _ => false
    },
  )
}

///|
test "binding and proof scopes apply to every operation, never substitute for root" {
  let unscoped = @token.issue(key=b"demo", identifier=b"grant").third_party(
    key=b"otp",
    identifier=b"challenge",
    nonce=Bytes::make(24, 1),
  )
  let root = issue(base).third_party(
    key=b"otp",
    identifier=b"challenge",
    nonce=Bytes::make(24, 2),
  )
  let proof = @delegation.issue(key=b"otp", identifier=b"challenge", scope={
    ..base,
    methods: ["GET"],
    max_units: 4L,
  })
  assert_true(
    decision(unscoped, trusted, discharges=[unscoped.prepare_for_request(proof)])
    is Some(MissingScope),
  )
  assert_true(decision(root, trusted) is Some(Denied(MissingDischarge(1))))
  assert_true(
    decision(root, trusted, discharges=[proof]) is Some(Denied(BadBinding)),
  )
  let bound = root.prepare_for_request(proof)
  assert_true(decision(root, trusted, discharges=[bound]) is None)
  let costly = { ..trusted, operations: [single, single], }
  assert_true(
    decision(root, costly, discharges=[bound]) is Some(Denied(Unsatisfied(0))),
  )
  let child = @delegation.attenuate(root, scope={ ..base, expires_at: 150L, })
  assert_true(
    decision(child, trusted, discharges=[bound]) is Some(Denied(BadBinding)),
  )
  let fresh = child.prepare_for_request(proof)
  @delegation.authorize_wire(
    @codec.encode(child, V2Json),
    key=b"demo",
    expected_identifier=b"grant",
    request=trusted,
    discharges=[@codec.encode(fresh, V1)],
  )
}

///|
test "wire limits include unused proofs and retain decoding errors" {
  let wire = @codec.encode(issue(base), V2)
  let size = wire.length()
  @delegation.authorize_wire(
    wire,
    key=b"demo",
    expected_identifier=b"grant",
    request=trusted,
    max_record_bytes=size,
    max_total_bytes=size,
    max_discharges=0,
  )
  assert_true(
    try {
      @delegation.authorize_wire(
        wire,
        key=b"demo",
        expected_identifier=b"grant",
        request=trusted,
        discharges=[wire],
        max_total_bytes=size,
      )
      false
    } catch {
      Decode(RequestTooLarge(_)) => true
      _ => false
    },
  )
  assert_true(
    try {
      @delegation.authorize_wire(
        wire,
        key=b"demo",
        expected_identifier=b"grant",
        request=trusted,
        discharges=[wire],
        max_discharges=0,
      )
      false
    } catch {
      Decode(TooManyDischarges(1, 0)) => true
      _ => false
    },
  )
  assert_true(
    try {
      @delegation.authorize_wire(
        wire,
        key=b"demo",
        expected_identifier=b"grant",
        request=trusted,
        discharges=[wire, b""],
      )
      false
    } catch {
      Decode(InvalidDischarge(1, _)) => true
      _ => false
    },
  )
}
