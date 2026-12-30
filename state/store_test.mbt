///|
let scope : @delegation.Scope = {
  audience: "reports",
  tenant: "north",
  methods: ["GET"],
  resource: Subtree("/reports"),
  not_before: 1L,
  expires_at: 20L,
  max_units: 100L,
}

///|
fn store(capacity~ : Int32 = 2, history~ : Int32 = 5) -> @state.Store raise {
  @state.Store::new(
    key=Bytes::make(32, 1),
    prefix=Bytes::make(16, 2),
    capacity~,
    history_limit=history,
  )
}

///|
fn request(now~ : Int64 = 2L, units~ : Int64 = 4L) -> @delegation.Request {
  {
    audience: "reports",
    tenant: "north",
    now,
    operations: [{ verb: "GET", path: "/reports/7", units, }],
  }
}

///|
test "attenuated copies share root counts and units" {
  let s = store()
  let m = s.issue(scope~, now=1L, requests=2, units=12L)
  let child = @delegation.attenuate(m, scope={
    ..scope,
    resource: Exact("/reports/7"),
  })
  let first = s.consume(
    child,
    expected_identifier=m.identifier,
    request=request(),
  )
  let last = s.consume(m, expected_identifier=m.identifier, request=request())
  assert_eq(first.remaining_units, 8L)
  assert_eq(first.remaining_requests, 1)
  assert_eq(last.remaining_units, 4L)
  assert_true(last.status(now=2L) is Exhausted)
  assert_true(
    try {
      ignore(
        s.consume(child, expected_identifier=m.identifier, request=request()),
      )
      false
    } catch {
      Inactive(Exhausted) => true
      _ => false
    },
  )
}

///|
test "batch rejection never spends partially or changes another grant" {
  let s = store()
  let m = s.issue(scope~, now=1L, requests=4, units=7L)
  let other = s.issue(scope~, now=1L, requests=1, units=9L)
  let before = s.balance(m.identifier)
  let op = request().operations[0]
  let batch = { ..request(), operations: [op, op], }
  assert_true(
    try {
      ignore(s.consume(m, expected_identifier=m.identifier, request=batch))
      false
    } catch {
      InsufficientUnits => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(
        s.consume(other, expected_identifier=m.identifier, request=request()),
      )
      false
    } catch {
      Rejected(Denied(WrongIdentifier)) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(
        s.consume(m, expected_identifier=m.identifier, request={
          ..request(),
          tenant: "other",
        }),
      )
      false
    } catch {
      Rejected(_) => true
      _ => false
    },
  )
  assert_true(s.balance(m.identifier) == before)
  assert_eq(s.balance(other.identifier).remaining_units, 9L)
  let last = s.consume(
    m,
    expected_identifier=m.identifier,
    request=request(units=7L),
  )
  assert_true(last.status(now=2L) is Exhausted)
}

///|
test "revoke is idempotent, root and child are both rejected" {
  let s = store()
  let m = s.issue(scope~, now=1L, requests=5, units=30L)
  let child = @delegation.attenuate(m, scope={ ..scope, max_units: 5L, })
  assert_true(s.revoke(m.identifier, now=2L))
  assert_false(s.revoke(m.identifier, now=2L))
  for t in [m, child] {
    assert_true(
      try {
        ignore(
          s.consume(t, expected_identifier=m.identifier, request=request()),
        )
        false
      } catch {
        Inactive(Revoked) => true
        _ => false
      },
    )
  }
  assert_eq(s.balance(m.identifier).remaining_units, 30L)
}

///|
test "bounded store collects at expiry and never reuses a retired ID" {
  let s = store(capacity=1)
  let m = s.issue(scope~, now=1L, requests=1, units=5L)
  let next = { ..scope, expires_at: 40L, }
  assert_true(
    try {
      ignore(s.issue(scope=next, now=19L, requests=1, units=1L))
      false
    } catch {
      Capacity => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(
        s.consume(m, expected_identifier=m.identifier, request=request(now=20L)),
      )
      false
    } catch {
      Inactive(Expired) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(s.revoke(m.identifier, now=20L))
      false
    } catch {
      Inactive(Expired) => true
      _ => false
    },
  )
  let fresh = s.issue(scope=next, now=20L, requests=1, units=1L)
  assert_true(fresh.identifier != m.identifier)
  assert_eq(s.size(), 1)
  assert_true(
    try {
      ignore(
        s.consume(m, expected_identifier=m.identifier, request=request(now=20L)),
      )
      false
    } catch {
      UnknownGrant => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(s.collect(now=19L))
      false
    } catch {
      ClockRegression => true
      _ => false
    },
  )
  assert_eq(s.collect(now=40L), 1)
  assert_eq(s.size(), 0)
}

///|
test "shorter child expiry does not consume or retire the parent" {
  let s = store()
  let m = s.issue(scope~, now=1L, requests=2, units=12L)
  let child = @delegation.attenuate(m, scope={ ..scope, expires_at: 2L, })
  assert_true(
    try {
      ignore(
        s.consume(child, expected_identifier=m.identifier, request=request()),
      )
      false
    } catch {
      Rejected(_) => true
      _ => false
    },
  )
  assert_eq(
    s.consume(m, expected_identifier=m.identifier, request=request()).remaining_requests,
    1,
  )
}

///|
test "audit ring retains ordered snapshots and logs only committed units" {
  let s = store(history=2)
  let m = s.issue(scope~, now=1L, requests=2, units=8L)
  let snapshot = s.history()
  ignore(s.consume(m, expected_identifier=m.identifier, request=request()))
  assert_true(
    try {
      ignore(
        s.consume(
          m,
          expected_identifier=m.identifier,
          request=request(units=5L),
        ),
      )
      false
    } catch {
      InsufficientUnits => true
      _ => false
    },
  )
  let events = s.history()
  assert_true(snapshot[0].action is Issued)
  assert_true(events[0].action is Consumed && events[1].action is Refused)
  assert_eq(events[0].units, 4L)
  assert_eq(events[1].units, 0L)
  ignore(s.revoke(m.identifier, now=3L))
  assert_true(s.history()[1].action is Cancelled)
  let quiet = store(history=0)
  ignore(quiet.issue(scope~, now=1L, requests=1, units=1L))
  assert_true(quiet.history().is_empty())
}

///|
test "configuration and budget validation allocate nothing" {
  assert_true(
    try {
      ignore(store(capacity=0))
      false
    } catch {
      @state.InvalidConfiguration => true
      _ => false
    },
  )
  let s = store()
  assert_true(
    try {
      ignore(s.issue(scope~, now=1L, requests=0, units=1L))
      false
    } catch {
      InvalidBudget => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(
        s.issue(scope={ ..scope, methods: [], }, now=1L, requests=1, units=1L),
      )
      false
    } catch {
      Rejected(InvalidScope) => true
      _ => false
    },
  )
  assert_eq(s.size(), 0)
  assert_true(s.history().is_empty())
}
