///|
fn denied(
  m : @token.Macaroon,
  ds : Array[@token.Macaroon],
  facts~ : Array[Bytes] = [],
) -> @verifier.Denied? {
  try {
    @verifier.verify(m, key=b"root-key", exact=facts, discharges=ds)
    None
  } catch {
    e => Some(e)
  }
}

///|
test "signature, wrong key, order and every required predicate" {
  let root = @token.issue(key=b"root-key", identifier=b"r")
  let m = root.restrict(b"a").restrict(b"b")
  @verifier.verify(m, key=b"root-key", exact=[b"a"], general=x => x == b"b")
  assert_true(denied(m, [], facts=[b"a"]) is Some(Unsatisfied(1)))
  assert_true(denied(m, [], facts=[b"b"]) is Some(Unsatisfied(0)))
  let other = @token.issue(key=b"wrong", identifier=b"r")
  assert_true(denied(other, []) is Some(BadSignature))
  let changed : @token.Macaroon = { ..m, signature: Bytes::make(32, 0), }
  assert_true(denied(changed, [], facts=[b"a", b"b"]) is Some(BadSignature))
  let swapped : @token.Macaroon = {
    ..m,
    caveats: [m.caveats[1], m.caveats[0]],
  }
  assert_true(denied(swapped, [], facts=[b"a", b"b"]) is Some(BadSignature))
}

///|
test "issue_48 checks every discharge with the same identifier" {
  let root = @token.issue(key=b"root-key", identifier=b"root-id", location=b"")
    .restrict(b"wonderful")
    .third_party(
      location=b"bob",
      key=b"bob-caveat-root-key",
      identifier=b"bob-is-great",
      nonce=Bytes::make(24, 1),
    )
  let d = @token.issue(
    key=b"bob-caveat-root-key",
    identifier=b"bob-is-great",
    location=b"bob",
  )
  let a = root.prepare_for_request(d.restrict(b"splendid"))
  let b = root.prepare_for_request(d.restrict(b"top of the world"))
  let checked : Array[Bytes] = []
  @verifier.verify(root, key=b"root-key", discharges=[a, b], general=x => {
    checked.push(x)
    true
  })
  assert_true(checked == [b"wonderful", b"splendid", b"top of the world"])
  assert_true(
    denied(root, [a, b], facts=[b"wonderful", b"top of the world"]) is None,
  )
}

///|
test "a missing, unbound, wrongly bound or unsatisfied discharge never grants access" {
  let base = @token.issue(key=b"root-key", identifier=b"r")
  let root = base.third_party(
    key=b"k",
    identifier=b"id",
    nonce=Bytes::make(24, 2),
  )
  let d = @token.issue(key=b"k", identifier=b"id").restrict(b"mfa")
  let bound = root.prepare_for_request(d)
  let facts = [b"mfa"]
  assert_true(denied(root, [], facts~) is Some(MissingDischarge(0)))
  assert_true(denied(root, [d], facts~) is Some(BadBinding))
  assert_true(
    denied(root, [base.prepare_for_request(d)], facts~) is Some(BadBinding),
  )
  assert_true(denied(root, [bound]) is Some(Unsatisfied(0)))
  assert_true(denied(root, [bound], facts~) is None)
  let fake = @token.issue(key=b"wrong", identifier=b"id")
  assert_true(
    denied(root, [root.prepare_for_request(fake)], facts~) is Some(BadBinding),
  )
  let c : @token.Caveat = { ..root.caveats[0], vid: Some(Bytes::make(72, 0)), }
  let forged : @token.Macaroon = {
    ..root,
    caveats: [c],
    signature: c.update(base.signature),
  }
  assert_true(denied(forged, [bound], facts~) is Some(InvalidBox(0)))
}

///|
test "siblings and a nested proof all bind to the final root" {
  let nonce = Bytes::make(24, 3)
  let root = @token.issue(key=b"root-key", identifier=b"r")
    .third_party(key=b"a", identifier=b"A", nonce~)
    .third_party(key=b"b", identifier=b"B", nonce~)
  let a = @token.issue(key=b"a", identifier=b"A").third_party(
    key=b"c",
    identifier=b"C",
    nonce~,
  )
  let b = @token.issue(key=b"b", identifier=b"B")
  let c = @token.issue(key=b"c", identifier=b"C").restrict(b"fresh")
  let da = root.prepare_for_request(a)
  let db = root.prepare_for_request(b)
  let dc = root.prepare_for_request(c)
  let facts = [b"fresh"]
  assert_true(denied(root, [db, da, dc], facts~) is None)
  assert_true(denied(root, [da, db], facts~) is Some(MissingDischarge(0)))
  assert_true(denied(root, [da, dc], facts~) is Some(MissingDischarge(1)))
  assert_true(denied(root, [da, db, dc]) is Some(Unsatisfied(0)))
  assert_true(
    denied(root, [da, db, a.prepare_for_request(c)], facts~) is Some(BadBinding),
  )
}

///|
test "cyclic proof graph terminates" {
  let root = @token.issue(key=b"root-key", identifier=b"r").third_party(
    key=b"a",
    identifier=b"A",
    nonce=Bytes::make(24, 4),
  )
  let a = @token.issue(key=b"a", identifier=b"A").third_party(
    key=b"a",
    identifier=b"A",
    nonce=Bytes::make(24, 5),
  )
  assert_true(denied(root, [root.prepare_for_request(a)]) is Some(Cycle))
}

///|
test "README bank proof requires both account and time predicates" {
  let key = b"this is a different super-secret key; never use the same secret twice"
  let shared = b"4; guaranteed random by a fair toss of the dice"
  let cid = b"this was how we remind auth of key/pred"
  let account = b"account = 3735928559"
  let time = b"time < 2020-01-01T00:00"
  let root = @token.issue(
      key~,
      identifier=b"we used our other secret key",
      location=b"http://mybank/",
    )
    .restrict(account)
    .third_party(
      key=shared,
      identifier=cid,
      location=b"http://auth.mybank/",
      nonce=Bytes::make(24, 0),
    )
  let proof = @token.issue(
    key=shared,
    identifier=cid,
    location=b"http://auth.mybank/",
  ).restrict(time)
  let bound = root.prepare_for_request(proof)
  // Facts reproduce the reference request before its deadline.
  @verifier.verify(root, key~, exact=[account, time], discharges=[bound])
  assert_true(
    try {
      @verifier.verify(root, key~, exact=[account, time], discharges=[proof])
      false
    } catch {
      BadBinding => true
      _ => false
    },
  )
  assert_true(
    try {
      @verifier.verify(root, key~, exact=[account], discharges=[bound])
      false
    } catch {
      Unsatisfied(0) => true
      _ => false
    },
  )
}

///|
test "64 nested discharges work and one more hits the recursion limit" {
  let root = @token.issue(key=b"root-key", identifier=b"depth").third_party(
    key=b"shared",
    identifier=b"\x01",
    nonce=Bytes::make(24, 0),
  )
  let ds : Array[@token.Macaroon] = []
  for i in 1..<66 {
    let current = @token.issue(
      key=b"shared",
      identifier=Bytes::make(1, i.to_byte()),
    )
    if i == 64 {
      ds.push(root.prepare_for_request(current))
      assert_true(denied(root, ds) is None)
      ignore(ds.pop())
    }
    let next = current.third_party(
      key=b"shared",
      identifier=Bytes::make(1, (i + 1).to_byte()),
      nonce=Bytes::make(24, i.to_byte()),
    )
    ds.push(root.prepare_for_request(next))
  }
  assert_true(denied(root, ds) is Some(WorkLimit))
}
