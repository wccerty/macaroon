///|
let reports : @policy.Target = {
  audience: b"reports",
  verb: b"GET",
  path: b"/reports/7",
}

///|
fn base() -> @token.Macaroon {
  @token.issue(key=b"k", identifier=b"report-7")
}

///|
fn decision(
  root : @token.Macaroon,
  target~ : @policy.Target = reports,
  now~ : Int64 = 100L,
  proofs~ : Array[@token.Macaroon] = [],
) -> @policy.PolicyError? {
  try {
    @policy.authorize(
      root,
      target~,
      now~,
      key=b"k",
      expected_identifier=b"report-7",
      discharges=proofs,
    )
    None
  } catch {
    e => Some(e)
  }
}

///|
test "time window is inclusive at start, exclusive at expiry on all wires" {
  let link = @policy.restrict(
    base(),
    target=reports,
    not_before=100L,
    expires_at=200L,
  )
  for format in [@codec.V1, V2, V2Json] {
    let m = @codec.decode(@codec.encode(link, format))
    assert_true(decision(m, now=99L) is Some(Rejected(Unsatisfied(3))))
    assert_true(decision(m) is None)
    assert_true(decision(m, now=199L) is None)
    assert_true(decision(m, now=200L) is Some(Rejected(Unsatisfied(4))))
  }
}

///|
test "target matches exact audience method and path independently" {
  let m = @policy.restrict(base(), target=reports, expires_at=200L)
  assert_true(
    decision(m, target={ ..reports, audience: b"other", })
    is Some(Rejected(Unsatisfied(0))),
  )
  assert_true(
    decision(m, target={ ..reports, verb: b"POST", })
    is Some(Rejected(Unsatisfied(1))),
  )
  assert_true(
    decision(m, target={ ..reports, path: b"/reports/70", })
    is Some(Rejected(Unsatisfied(2))),
  )
  assert_true(
    decision(m.restrict(b"unknown")) is Some(Rejected(Unsatisfied(4))),
  )
  let narrower = @policy.restrict(m, target=reports, expires_at=150L)
  assert_true(decision(narrower, now=149L) is None)
  assert_true(decision(narrower, now=150L) is Some(Rejected(Unsatisfied(7))))
  assert_true(
    decision(narrower.restrict(b"time < 999"), now=150L)
    is Some(Rejected(Unsatisfied(7))),
  )
}

///|
test "unrestricted grants, incomplete grants and duplicate substitution fail" {
  let required = [
    b"audience = reports", b"method = GET", b"path = /reports/7", b"time < 200",
  ]
  assert_true(decision(base()) is Some(IncompleteScope))
  for i in 0..<4 {
    let items = required.copy()
    items[i] = items[(i + 1) % 4]
    assert_true(decision(base().restrict_all(items)) is Some(IncompleteScope))
  }
  let wrong = @token.issue(key=b"k", identifier=b"report-8").restrict_all(
    required,
  )
  assert_true(decision(wrong) is Some(Rejected(WrongIdentifier)))
  assert_true(
    decision({ ..wrong, signature: b"", }) is Some(Rejected(BadSignature)),
  )
}

///|
test "reject ambiguous paths, methods and audience values at either boundary" {
  let invalid : Array[@policy.Target] = [
    { ..reports, verb: b"", },
    { ..reports, verb: b"Get", },
    { ..reports, audience: b"", },
    { ..reports, audience: b"one\ntwo", },
  ]
  for
    path in [
      b"", b"relative", b"//a", b"/a/", b"/./b", b"/a/..", b"/a%2fb", b"/a?x", b"/a#b",
      b"/a\\b", b"/\xff",
    ] {
    invalid.push({ ..reports, path, })
  }
  for target in invalid {
    assert_true(
      try {
        ignore(@policy.restrict(base(), target~, expires_at=200L))
        false
      } catch {
        InvalidTarget => true
        _ => false
      },
    )
    assert_true(decision(base(), target~) is Some(InvalidTarget))
  }
  for path in [b"/", b"/.well-known/ABC_0~"] {
    let target : @policy.Target = { ..reports, path, }
    assert_true(
      decision(@policy.restrict(base(), target~, expires_at=200L), target~)
      is None,
    )
  }
}

///|
test "reject invalid clock values and invalid issuance windows" {
  assert_true(decision(base(), now=-1L) is Some(InvalidTime))
  for (start, end) in [(0L, 0L), (-1L, 50L), (10L, 10L), (10L, 9L)] {
    assert_true(
      try {
        ignore(
          @policy.restrict(
            base(),
            target=reports,
            not_before=start,
            expires_at=end,
          ),
        )
        false
      } catch {
        InvalidTime => true
        _ => false
      },
    )
  }
}

///|
test "timestamps are canonical Int64 decimal seconds, never floating point" {
  let m = @policy.restrict(
    base(),
    target=reports,
    not_before=0L,
    expires_at=9223372036854775807L,
  )
  assert_true(decision(m, now=0L) is None)
  assert_true(decision(m, now=9223372036854775806L) is None)
  assert_true(
    decision(m, now=9223372036854775807L) is Some(Rejected(Unsatisfied(4))),
  )
  for
    s in [
      b"", b"-1", b"+200", b"0200", b"2e2", b"200 ", b"200\x00", b"9223372036854775808",
      b"18446744073709551616",
    ] {
    for prefix in [b"time < ", b"time >= "] {
      assert_true(
        decision(m.restrict(prefix + s)) is Some(Rejected(Unsatisfied(5))),
      )
    }
  }
}

///|
test "third-party CID and proof cannot provide a missing root expiration" {
  let root = base()
    .restrict_all([b"audience = reports", b"method = GET", b"path = /reports/7"])
    .third_party(key=b"s", identifier=b"time < 200", nonce=Bytes::make(24, 2))
  let proof = @token.issue(key=b"s", identifier=b"time < 200").restrict(
    b"time < 150",
  )
  assert_true(
    decision(root, proofs=[root.prepare_for_request(proof)])
    is Some(IncompleteScope),
  )
  let link = root.restrict(b"time < 200")
  let bound = link.prepare_for_request(proof)
  assert_true(decision(link, proofs=[bound]) is None)
  assert_true(
    decision(link, now=150L, proofs=[bound]) is Some(Rejected(Unsatisfied(0))),
  )
  assert_true(decision(link, proofs=[proof]) is Some(Rejected(BadBinding)))
  assert_true(
    try {
      @policy.authorize(
        link,
        key=b"k",
        expected_identifier=b"report-7",
        target=reports,
        now=100L,
        discharges=[bound],
        check_locations=m => m.identifier == b"report-7",
      )
      false
    } catch {
      Rejected(WrongLocation) => true
      _ => false
    },
  )
}
