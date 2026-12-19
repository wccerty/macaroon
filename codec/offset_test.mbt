///|
test "v1 reports packet starts within the decoded byte stream" {
  let id = b"0011identifier x\n"
  let sig = b"002fsignature " + Bytes::make(32, 0) + b"\n"
  for
    (body, expected) in [
      (b"000abad x\n", 0),
      (id + id, 17),
      (id + b"000acid y\n000abad z\n", 27),
      (id + sig + b"x", 64),
    ] {
    assert_true(
      try {
        ignore(@codec.decode_v1(@base64.encode(body)))
        false
      } catch {
        BadTag(at) => at == expected
        _ => false
      },
    )
  }
}

///|
test "v2 reports the beginning of invalid tags, including multi-byte tags" {
  let head = b"\x02\x02\x01x\x00"
  for
    (wire, expected) in [
      (b"\x02\x03", 1),
      (b"\x02\x01\x00\x04", 3),
      (b"\x02\x02\x00\x01", 3),
      (head + b"\x80\x01", 5),
      (head + b"\x02\x00\x02", 7),
      (head + b"\x02\x00\x04\x00\x04", 9),
      (head + b"\x00\x01", 6),
      (head + b"\x00\x06\x20" + Bytes::make(32, 0) + b"\x00", 40),
    ] {
    assert_true(
      try {
        ignore(@codec.decode_v2(wire))
        false
      } catch {
        BadTag(at) => at == expected
        _ => false
      },
    )
  }
}
