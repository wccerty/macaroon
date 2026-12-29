///|
// Fixed-width, distinct IDs keep the capacity test independent of collisions.
fn allocation(i : Int32, now : Int64, ttl : String) -> @access.Request {
  {
    ..create(),
    now,
    ttl,
    fresh_id: "abcdefabcdefabcdefabcdefabc" + (10000 + i).to_string(),
  }
}

///|
fn fill_slots(service : @access.Service, start : Int32) -> Unit raise {
  for i in start..<1024 {
    assert_eq(service.handle(allocation(i, 100L, "30")).status, 201)
  }
}

///|
test "a full grant store rejects new shares until the last read releases a slot" {
  let service = @access.Service::new(secret(), Catalog)
  let token = share(service)
  fill_slots(service, 1)
  let pending = allocation(1024, 101L, "30")
  assert_eq(service.handle(pending).status, 503)
  assert_eq(service.handle(read(token, 101L)).status, 200)
  assert_eq(service.handle(pending).status, 201)
  assert_eq(service.handle(allocation(1025, 101L, "30")).status, 503)
  assert_eq(service.handle(read(token, 101L)).status, 403)
}

///|
test "at expiry exactly one slot is reclaimed without losing live shares" {
  let service = @access.Service::new(secret(), Catalog)
  let live = share(service)
  let first = service.handle(allocation(1, 100L, "10"))
  guard first.status == 201 && first.body is { "token": String(expired), .. } else {
    fail("missing short-lived grant")
  }
  fill_slots(service, 2)
  assert_eq(service.handle(allocation(1024, 109L, "30")).status, 503)
  assert_eq(service.handle(allocation(1024, 110L, "30")).status, 201)
  assert_eq(service.handle(allocation(1025, 110L, "30")).status, 503)
  assert_eq(service.handle(read(expired, 110L)).status, 403)
  assert_eq(service.handle(read(live, 110L)).status, 200)
}

///|
fn invoice_catalog(rows : Int32) -> String {
  let result = StringBuilder()
  result.write_string("[")
  for i in 0..<rows {
    if i > 0 {
      result.write_string(",")
    }
    result.write_string(
      "{\"report\":\"7\",\"invoice\":\"\{i}\",\"cents\":\"100000\"}",
    )
  }
  result.write_string("]")
  result.to_string()
}

///|
test "ten thousand maximum invoices sum exactly and one more row rejects the catalog" {
  let service = @access.Service::new(secret(), invoice_catalog(10000))
  let token = share(service)
  let response = service.handle(read(token, 100L))
  assert_eq(response.status, 200)
  assert_true(
    response.body
    is {
      "invoices": Number(10000.0, ..),
      "total_cents": Number(1000000000.0, ..),
      ..
    },
  )
  let overflow = invoice_catalog(10001)
  // Everything is ASCII and the extra row still fits under the separate byte cap.
  assert_true(overflow.length() < 1048576)
  assert_true(
    try {
      ignore(@access.Service::new(secret(), overflow))
      false
    } catch {
      BadInput => true
      _ => false
    },
  )
}
