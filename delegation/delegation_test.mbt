///|
let base : @delegation.Scope = {
  audience: "warehouse",
  tenant: "north",
  methods: ["GET", "POST"],
  resource: Subtree("/reports"),
  not_before: 100L,
  expires_at: 200L,
  max_units: 10L,
}

///|
let single : @delegation.Operation = {
  verb: "GET",
  path: "/reports/7",
  units: 4L,
}

///|
let trusted : @delegation.Request = {
  audience: "warehouse",
  tenant: "north",
  now: 100L,
  operations: [single],
}

///|
test "field validation is independent of the signed decision" {
  assert_true(base.valid())
  assert_false({ ..base, methods: ["POST", "GET"], }.valid())
  assert_false({ ..base, expires_at: base.not_before, }.valid())
  assert_false({ ..trusted, operations: [], }.valid())
  let outside = { ..trusted, tenant: "south", }
  assert_true(outside.valid())
  assert_true(decision(issue(base), outside) is Some(Denied(_)))
}

///|
fn issue(
  scope : @delegation.Scope,
) -> @token.Macaroon raise @delegation.GrantError {
  @delegation.issue(key=b"demo", identifier=b"grant", scope~)
}

///|
fn decision(
  token : @token.Macaroon,
  request : @delegation.Request,
  discharges~ : Array[@token.Macaroon] = [],
) -> @delegation.GrantError? {
  try {
    @delegation.authorize(
      token,
      key=b"demo",
      expected_identifier=b"grant",
      request~,
      discharges~,
    )
    None
  } catch {
    e => Some(e)
  }
}

///|
test "intersections commute and preserve only shared rights" {
  let partner : @delegation.Scope = {
    ..base,
    methods: ["DELETE", "GET"],
    resource: Subtree("/reports/7"),
    not_before: 50L,
    expires_at: 130L,
    max_units: 3L,
  }
  let shared = base.intersect(partner)
  assert_true(shared == partner.intersect(base))
  assert_true(shared == { ..partner, methods: ["GET"], not_before: 100L, })
  let leaf = { ..base, resource: @delegation.Exact("/reports/7"), }
  assert_true(shared.intersect(leaf) == leaf.intersect(shared))
  assert_true(shared.intersect(leaf).resource is Exact("/reports/7"))
  assert_true(base.intersect(base) == base)
  assert_true(
    try {
      ignore(base.intersect({ ..base, methods: [], }))
      false
    } catch {
      InvalidScope => true
      _ => false
    },
  )
}

///|
test "empty intersections fail without a fallback scope" {
  for
    other in [
      { ..base, audience: "elsewhere", },
      { ..base, tenant: "south", },
      { ..base, methods: ["DELETE"], },
      { ..base, resource: Subtree("/reports-old"), },
      { ..base, resource: Exact("/report"), },
      { ..base, not_before: 200L, expires_at: 201L, },
    ] {
    assert_true(
      try {
        ignore(base.intersect(other))
        false
      } catch {
        Disjoint => true
        _ => false
      },
    )
  }
}

///|
test "method lists use ASCII ordering, prefix order and a sixteen-entry ceiling" {
  let widest = {
    ..base,
    methods: [
      "A", "B", "C", "D", "DELETE", "E", "F", "G", "GET", "GETALL", "H", "I", "J",
      "K", "L", "M",
    ],
  }
  let root = issue(widest)
  assert_true(@delegation.inspect_unverified(root) == widest)
  assert_true(decision(root, trusted) is None)
  for
    scope in [
      { ..base, methods: ["GETALL", "GET"], },
      { ..base, methods: ["GET", "DELETE"], },
      {
        ..base,
        methods: [
          "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O",
          "P", "Q",
        ],
      },
    ] {
    assert_true(
      try {
        ignore(issue(scope))
        false
      } catch {
        InvalidScope => true
        _ => false
      },
    )
  }
}

///|
test "scope intersection agrees with both independent authorization decisions" {
  let scopes : Array[@delegation.Scope] = [
    base,
    { ..base, resource: Exact("/reports/7"), },
    { ..base, resource: Exact("/reports/8"), },
    { ..base, methods: ["POST"], },
    { ..base, resource: Subtree("/"), },
    { ..base, resource: Subtree("/reports/7"), max_units: 2L, },
    { ..base, tenant: "south", },
  ]
  let requests : Array[@delegation.Request] = [
    trusted,
    { ..trusted, tenant: "south", },
    { ..trusted, operations: [{ ..single, path: "/reports/8", }], },
    { ..trusted, operations: [{ ..single, verb: "POST", units: 1L, }], },
    {
      ..trusted,
      operations: [{ ..single, path: "/reports/7/totals", units: 2L, }],
    },
  ]
  for left in scopes {
    let original = issue(left)
    for right in scopes {
      let other = issue(right)
      let common = Some(issue(left.intersect(right))) catch {
        Disjoint => None
        e => raise e
      }
      for req in requests {
        let expected = decision(original, req) is None &&
          decision(other, req) is None
        let actual = common is Some(grant) && decision(grant, req) is None
        assert_eq(actual, expected)
      }
    }
  }
}

///|
test "tenant, audience, time, verb and path all bind independently" {
  let root = issue(base)
  assert_true(decision(root, trusted) is None)
  assert_true(decision(root, { ..trusted, now: 199L, }) is None)
  for
    request in [
      { ..trusted, now: 99L, },
      { ..trusted, now: 200L, },
      { ..trusted, tenant: "south", },
      { ..trusted, audience: "other", },
      { ..trusted, operations: [{ ..single, verb: "DELETE", }], },
      { ..trusted, operations: [{ ..single, path: "/reports-old", }], },
      { ..trusted, operations: [{ ..single, path: "/", }], },
    ] {
    assert_true(decision(root, request) is Some(Denied(Unsatisfied(0))))
  }
}

///|
test "subtree includes itself while exact paths never include children" {
  let all = issue({ ..base, resource: Subtree("/"), })
  let folder = @delegation.attenuate(all, scope=base)
  let leaf = @delegation.attenuate(folder, scope={
    ..base,
    resource: Exact("/reports"),
  })
  let request = { ..trusted, operations: [{ ..single, path: "/reports", }], }
  assert_true(decision(folder, request) is None)
  assert_true(decision(leaf, request) is None)
  assert_true(decision(leaf, trusted) is Some(Denied(Unsatisfied(2))))
  assert_true(decision(folder, trusted) is None)
}

///|
test "attenuation is immutable, idempotent and checked against the entire chain" {
  let original = issue(base)
  let narrow = { ..base, methods: ["GET"], max_units: 5L, expires_at: 130L, }
  let child = @delegation.attenuate(original, scope=narrow)
  assert_true(original.caveats.length() == 1 && child.caveats.length() == 2)
  assert_true(@delegation.attenuate(child, scope=narrow) == child)
  assert_true(@delegation.inspect_unverified(child) == narrow)
  for
    proposal in [
      { ..narrow, max_units: 6L, },
      { ..narrow, resource: Subtree("/"), },
      { ..narrow, methods: ["GET", "POST"], },
      { ..narrow, expires_at: 131L, },
      { ..narrow, not_before: 99L, },
    ] {
    assert_true(
      try {
        ignore(@delegation.attenuate(child, scope=proposal))
        false
      } catch {
        WouldWiden => true
        _ => false
      },
    )
  }
  // A holder can append a looser condition using the low-level API.
  // Verification still enforces every earlier grant.
  let extra = child.restrict(original.caveats[0].identifier)
  assert_true(@delegation.inspect_unverified(extra) == narrow)
  assert_true(
    decision(extra, { ..trusted, now: 130L, }) is Some(Denied(Unsatisfied(1))),
  )
}

///|
test "batch units are cumulative and all routes must match" {
  let root = issue(base)
  let write = { ..single, verb: "POST", units: 6L, }
  assert_true(
    decision(root, { ..trusted, operations: [single, write], }) is None,
  )
  for
    op in [
      { ..write, units: 7L, },
      { ..write, path: "/other", },
      { ..write, verb: "PATCH", },
    ] {
    assert_true(
      decision(root, { ..trusted, operations: [single, op], })
      is Some(Denied(Unsatisfied(0))),
    )
  }
}

///|
test "Int64 limits and repeated operations do not wrap" {
  let limit = 9223372036854775807L
  let root = issue({ ..base, max_units: limit, expires_at: limit, })
  let large = { ..single, units: limit - 4L, }
  assert_true(
    decision(root, { ..trusted, now: limit - 1L, operations: [large, single], })
    is None,
  )
  assert_true(
    decision(root, { ..trusted, operations: [large, single, single], })
    is Some(Denied(Unsatisfied(0))),
  )
  assert_true(
    decision(root, {
      ..trusted,
      operations: ReadOnlyArray::makei(128, _ => single),
    })
    is None,
  )
  assert_true(
    decision(root, {
      ..trusted,
      operations: ReadOnlyArray::makei(129, _ => single),
    })
    is Some(InvalidRequest),
  )
}

///|
test "reject invalid scopes and noncanonical routes at both boundaries" {
  let root = issue(base)
  for
    path in [
      "", "reports", "/reports//7", "/reports/7/", "/reports/.", "/reports/..", "/reports/%37",
      "/reports/7?q=1",
    ] {
    assert_true(
      try {
        ignore(issue({ ..base, resource: Exact(path), }))
        false
      } catch {
        InvalidScope => true
        _ => false
      },
    )
    assert_true(
      decision(root, { ..trusted, operations: [{ ..single, path, }], })
      is Some(InvalidRequest),
    )
  }
  for
    scope in [
      { ..base, methods: [], },
      { ..base, methods: ["GET", "GET"], },
      { ..base, methods: ["POST", "GET"], },
      { ..base, methods: ["get"], },
      { ..base, tenant: "a b", },
      { ..base, audience: "", },
      { ..base, not_before: -1L, },
      { ..base, expires_at: 100L, },
      { ..base, max_units: 0L, },
    ] {
    assert_true(
      try {
        ignore(issue(scope))
        false
      } catch {
        InvalidScope => true
        _ => false
      },
    )
  }
  for
    request in [
      { ..trusted, operations: [], },
      { ..trusted, now: -1L, },
      { ..trusted, operations: [{ ..single, units: 0L, }], },
      { ..trusted, operations: [{ ..single, verb: "get", }], },
    ] {
    assert_true(decision(root, request) is Some(InvalidRequest))
  }
}
