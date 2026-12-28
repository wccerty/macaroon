///|
const Catalog = "[{\"report\":\"7\",\"invoice\":\"alpha\",\"cents\":\"12\"},{\"report\":\"8\",\"invoice\":\"beta\",\"cents\":\"45\"}]"

///|
const Id = "abcdabcdabcdabcdabcdabcdabcdabcd"

///|
fn secret() -> Bytes {
  Bytes::make(32, 17)
}

///|
fn create() -> @access.Request {
  {
    verb: "POST",
    path: "/reports/7/shares",
    admin: true,
    token: "",
    ttl: "30",
    reads: "1",
    fresh_id: Id,
    now: 100L,
  }
}

///|
fn share(service : @access.Service) -> String raise {
  let res = service.handle(create())
  guard res.status == 201 && res.body is { "token": String(token), .. } else {
    fail("missing grant")
  }
  token
}

///|
fn read(token : String, now : Int64) -> @access.Request {
  { ..create(), verb: "GET", path: "/reports/7", admin: false, token, now, }
}

///|
test "canonical positive counts are bounded without rounding or overflow" {
  assert_eq(@access.count("1", 1), 1)
  assert_eq(@access.count("2147483647", 2147483647), 2147483647)
  for
    value in [
      "", "00", "01", "+1", "1 ", "0", "-1", "2147483648", "999999999999999999999",
    ] {
    assert_true(
      try {
        ignore(@access.count(value, 2147483647))
        false
      } catch {
        BadInput => true
        _ => false
      },
    )
  }
}

///|
test "restricting a grant cannot extend the original expiry" {
  let s = @access.scope("a", "reports", "GET", "/reports/7")
  let token = @access.issue(s, secret(), 100L, 30)
  let extended = @access.shorten(token, 101L, 3600)
  @access.verify(s, extended, secret(), 129L)
  assert_true(
    try {
      @access.verify(s, extended, secret(), 130L)
      false
    } catch {
      Denied => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(@access.issue(s, secret(), 9223372036854775807L, 1))
      false
    } catch {
      BadInput => true
      _ => false
    },
  )
}

///|
test "expiry, wrong signature and wrong route never consume a valid read" {
  let service = @access.Service::new(secret(), Catalog)
  let token = share(service)
  let narrower = @access.shorten(token, 101L, 2)
  let foreign = @access.issue(
    @access.scope(Id, "reports", "GET", "/reports/7"),
    Bytes::make(32, 18),
    100L,
    30,
  )
  assert_eq(service.handle(read(token, 99L)).status, 403)
  assert_eq(service.handle(read(foreign, 100L)).status, 403)
  assert_eq(
    service.handle({ ..read(token, 101L), path: "/reports/8", }).status,
    403,
  )
  assert_eq(service.handle(read(narrower, 103L)).status, 403)
  assert_eq(service.handle(read(token, 129L)).status, 200)
  assert_eq(service.handle(read(token, 129L)).status, 403)
}

///|
test "start is inclusive, expiry is exclusive and expired receipts are hidden" {
  let service = @access.Service::new(secret(), Catalog)
  let token = share(service)
  assert_eq(service.handle(read(token, 100L)).status, 200)
  let other = @access.Service::new(secret(), Catalog)
  let expired = share(other)
  assert_eq(other.handle(read(expired, 130L)).status, 403)
  assert_eq(
    other.handle({
      ..create(),
      verb: "GET",
      path: "/reports/7/shares/" + Id,
      now: 130L,
    }).status,
    404,
  )
}

///|
test "collision leaves the original allocation intact" {
  let service = @access.Service::new(secret(), Catalog)
  let token = share(service)
  assert_eq(service.handle({ ..create(), reads: "100", }).status, 503)
  assert_eq(service.handle(read(token, 102L)).status, 200)
  assert_eq(service.handle(read(token, 102L)).status, 403)
}

///|
test "revocation invalidates all copies but cannot affect another report" {
  let service = @access.Service::new(secret(), Catalog)
  let token = share(service)
  let copy = @access.shorten(token, 100L, 10)
  let revoke = { ..create(), verb: "DELETE", path: "/reports/7/shares/" + Id, }
  assert_eq(
    service.handle({ ..revoke, path: "/reports/8/shares/" + Id, }).status,
    404,
  )
  assert_eq(service.handle({ ..revoke, admin: false, }).status, 403)
  assert_eq(service.handle(revoke).status, 200)
  assert_eq(service.handle(revoke).status, 404)
  assert_eq(service.handle(read(copy, 101L)).status, 403)
  assert_eq(service.handle(read(token, 101L)).status, 403)
}

///|
test "bad catalogs fail as a whole" {
  let invalid = [
    "[]", "not json", "[{\"report\":\"7\",\"invoice\":\"dup\",\"cents\":\"42\"},{\"report\":\"8\",\"invoice\":\"dup\",\"cents\":\"1\"}]",
    "[{\"report\":\"01\",\"invoice\":\"a\",\"cents\":\"1\"}]", "[{\"report\":\"7\",\"invoice\":\"\",\"cents\":\"100\"}]",
    "[{\"report\":\"7\",\"invoice\":\"x\",\"cents\":\"1\",\"cents\":\"2\"}]", "[{\"report\":\"7\",\"invoice\":\"x\",\"cents\":\"100001\"}]",
    "[{\"report\":\"7\",\"invoice\":\"x\",\"cents\":0.5}]",
  ]
  for data in invalid {
    assert_true(
      try {
        ignore(@access.Service::new(secret(), data))
        false
      } catch {
        BadInput => true
        _ => false
      },
    )
  }
}

///|
test "invalid creation requests allocate nothing" {
  let service = @access.Service::new(secret(), Catalog)
  let base = create()
  for
    bad in [
      { ..base, ttl: "0", },
      { ..base, reads: "101", },
      { ..base, ttl: "3601", },
      { ..base, now: -1L, },
      { ..base, fresh_id: "short", },
    ] {
    assert_eq(service.handle(bad).status, 400)
  }
  assert_eq(service.handle({ ..base, admin: false, }).status, 403)
  assert_eq(service.handle({ ..base, ttl: "3600", reads: "100", }).status, 201)
}
