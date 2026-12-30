///|
test "all wire formats and attenuated copies use the same balance" {
  let s = store()
  let root = s.issue(scope~, now=1L, requests=4, units=12L)
  let copy = @delegation.attenuate(root, scope={ ..scope, max_units: 4L, })
  let expected_identifier = root.identifier
  for format in [@codec.V1, V2, V2Json] {
    let wire = @codec.encode(copy, format)
    let after = s.consume_wire(
      wire,
      expected_identifier~,
      request=request(),
      max_record_bytes=wire.length(),
      max_total_bytes=wire.length(),
    )
    assert_true(after == s.balance(expected_identifier))
  }
  let last = s.balance(expected_identifier)
  assert_eq(last.remaining_requests, 1)
  assert_true(last.status(now=2L) is Exhausted)
  assert_true(
    try {
      ignore(s.consume(root, expected_identifier~, request=request()))
      false
    } catch {
      Inactive(Exhausted) => true
      _ => false
    },
  )
}

///|
test "wire refusals preserve both quotas and advance the trusted clock" {
  let s = store(history=8)
  let root = s.issue(scope~, now=1L, requests=2, units=12L)
  let expected_identifier = root.identifier
  let before = s.balance(expected_identifier)
  let wire = @codec.encode(root, V2)
  assert_true(
    try {
      ignore(
        s.consume_wire(
          wire,
          expected_identifier~,
          request=request(),
          discharges=[b"bad"],
          max_discharges=0,
        ),
      )
      false
    } catch {
      Decode(TooManyDischarges(1, 0)) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(
        s.consume_wire(
          wire,
          expected_identifier~,
          request=request(),
          max_record_bytes=wire.length() - 1,
        ),
      )
      false
    } catch {
      Decode(InvalidRoot(InputTooLarge(_, _))) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(
        s.consume_wire(
          wire,
          expected_identifier~,
          request=request(),
          discharges=[b"bad"],
          max_total_bytes=wire.length(),
        ),
      )
      false
    } catch {
      Decode(RequestTooLarge(_)) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(
        s.consume_wire(wire, expected_identifier~, request=request(now=3L), discharges=[
          b"bad",
        ]),
      )
      false
    } catch {
      Decode(InvalidDischarge(0, _)) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(s.consume_wire(wire, expected_identifier~, request=request()))
      false
    } catch {
      ClockRegression => true
      _ => false
    },
  )
  assert_true(s.balance(expected_identifier) == before)
  let events = s.history()
  assert_eq(events.length(), 5)
  for i in 1..<5 {
    assert_true(events[i].action is Refused && events[i].units == 0L)
  }
}

///|
test "mixed format discharge must be bound and cannot bypass revocation" {
  let s = store()
  let root = s.issue(scope~, now=1L, requests=2, units=12L)
  let expected_identifier = root.identifier
  let gated = root.third_party(
    key=b"test",
    identifier=b"approval",
    nonce=Bytes::make(24, 1),
  )
  let proof = @token.issue(key=b"test", identifier=b"approval")
  let wire = @codec.encode(gated, V2Json)
  assert_true(
    try {
      ignore(
        s.consume_wire(wire, expected_identifier~, request=request(), discharges=[
          @codec.encode(proof, V1),
        ]),
      )
      false
    } catch {
      @state.Rejected(Denied(_)) => true
      _ => false
    },
  )
  let discharges = [@codec.encode(gated.prepare_for_request(proof), V1)]
  let after = s.consume_wire(
    wire,
    expected_identifier~,
    request=request(),
    discharges~,
  )
  assert_eq(after.remaining_requests, 1)
  assert_true(s.revoke(expected_identifier, now=2L))
  assert_true(
    try {
      ignore(
        s.consume_wire(
          wire,
          expected_identifier~,
          request=request(),
          discharges~,
        ),
      )
      false
    } catch {
      Inactive(Revoked) => true
      _ => false
    },
  )
}
