///|
fn request_error(
  root : Bytes,
  proofs : Array[Bytes],
  count~ : Int32 = 4,
  total~ : Int32 = 8192,
  record? : Int32,
) -> @codec.RequestError? {
  try {
    ignore(
      @codec.decode_request(
        root,
        discharges=proofs,
        max_discharges=count,
        max_total_bytes=total,
        max_record_bytes?=record,
      ),
    )
    None
  } catch {
    e => Some(e)
  }
}

///|
test "negative limits reject even an empty request, zero permits no discharges" {
  assert_true(request_error(b"", [], count=-1) is Some(InvalidLimits))
  assert_true(request_error(b"", [], total=-1) is Some(InvalidLimits))
  assert_true(request_error(b"", [], record=-1) is Some(InvalidLimits))
  assert_true(
    request_error(b"", [], total=0) is Some(InvalidRoot(Truncated(0))),
  )
  assert_true(
    request_error(b"?", [b""], count=0, total=0)
    is Some(TooManyDischarges(1, 0)),
  )
  let m = @token.issue(key=b"k", identifier=b"id")
  let wire = @codec.encode(m, V2)
  let (root, proofs) = @codec.decode_request(
    wire,
    discharges=[],
    max_discharges=0,
    max_total_bytes=wire.length(),
    max_record_bytes=wire.length(),
  )
  assert_true(root == m && proofs.is_empty())
}

///|
test "preflight catches a late oversized proof before parsing the root" {
  assert_true(request_error(b"?", [], total=0) is Some(RequestTooLarge(0)))
  assert_true(
    request_error(b"?", [], record=0) is Some(InvalidRoot(InputTooLarge(1, 0))),
  )
  assert_true(
    request_error(b"?", [b"?", b"??"], record=1)
    is Some(InvalidDischarge(1, InputTooLarge(2, 1))),
  )
  assert_true(
    request_error(b"?", [b"?", b"??"], total=3) is Some(RequestTooLarge(3)),
  )
}

///|
test "duplicate records count separately without overflowing the byte budget" {
  let proofs = Array::make(32768, Bytes::make(65536, 0))
  assert_true(
    request_error(b"", proofs, count=32768, total=2147483647)
    is Some(RequestTooLarge(2147483647)),
  )
}

///|
test "malformed records retain the original wire error and discharge index" {
  let root = @utf8.encode(root_v1)
  let proof = @utf8.encode(bound_v1)
  assert_true(request_error(b"?", [b""]) is Some(InvalidRoot(BadBase64)))
  assert_true(
    request_error(root, [proof, b"\x02"])
    is Some(InvalidDischarge(1, Truncated(1))),
  )
  assert_true(
    request_error(root, [b"\xff", proof]) is Some(InvalidDischarge(0, BadText)),
  )
}

///|
test "mixed wire formats fit at the exact aggregate limit and preserve proof order" {
  let wire = @utf8.encode(root_v1)
  let unbound = @base64.decode(plain_v2, url_safe=true)
  let bound = @codec.encode(@codec.decode_v1(bound_v1), V2Json)
  let total = wire.length() + unbound.length() + bound.length()
  let input = [unbound, bound]
  assert_true(
    request_error(wire, input, count=1) is Some(TooManyDischarges(2, 1)),
  )
  assert_true(
    request_error(wire, input, total=total - 1) is Some(RequestTooLarge(limit)) &&
    limit == total - 1,
  )
  let (root, proofs) = @codec.decode_request(
    wire,
    discharges=input,
    max_total_bytes=total,
    max_discharges=2,
  )
  assert_true(
    proofs == [@codec.decode_v1(plain_v1), @codec.decode_v1(bound_v1)],
  )
  @verifier.verify(
    root,
    key=b"root-secret",
    expected_identifier=b"root-19",
    exact=[b"read", b"fresh"],
    discharges=proofs,
  )
  assert_true(
    try {
      @verifier.verify(root, key=b"root-secret", exact=[b"read", b"fresh"], discharges=[
        proofs[0],
      ])
      false
    } catch {
      BadBinding => true
      _ => false
    },
  )
}

///|
test "sparse pymacaroons JSON is opt-in on both sides of the request" {
  let wire = @utf8.encode(root_json)
  let input = [@utf8.encode(bound_json)]
  assert_true(request_error(wire, input) is Some(InvalidRoot(BadField("v"))))
  assert_true(
    request_error(@utf8.encode(root_v1), input)
    is Some(InvalidDischarge(0, BadField("v"))),
  )
  let (root, proofs) = @codec.decode_request(
    wire,
    discharges=input,
    max_total_bytes=8192,
    max_discharges=1,
    pymacaroons=true,
  )
  @verifier.verify(
    root,
    key=b"root-secret",
    exact=[b"read", b"fresh"],
    discharges=proofs,
  )
}
