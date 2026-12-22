///|
test "all writers reject malformed signatures on public structs" {
  let m = @token.issue(key=b"k", identifier=b"i")
  for n in [0, 31, 33] {
    let invalid : @token.Macaroon = { ..m, signature: Bytes::make(n, 0), }
    for format in [@codec.V1, V2, V2Json] {
      assert_true(
        try {
          ignore(@codec.encode(invalid, format))
          false
        } catch {
          BadSignatureLength => true
          _ => false
        },
      )
    }
  }
}

///|
test "absent and empty VIDs remain distinct across all wire formats" {
  let base = @token.issue(key=b"k", identifier=b"i")
  let first = base.restrict(b"read")
  let c : @token.Caveat = { ..first.caveats[0], vid: Some(b""), }
  let third : @token.Macaroon = {
    ..base,
    caveats: [c],
    signature: c.update(base.signature),
  }
  for format in [@codec.V1, V2, V2Json] {
    let a = @codec.decode(@codec.encode(first, format))
    let b = @codec.decode(@codec.encode(third, format))
    assert_true(a == first && b == third)
    @verifier.verify(a, key=b"k", exact=[b"read"])
    assert_true(
      try {
        @verifier.verify(b, key=b"k", exact=[b"read"])
        false
      } catch {
        InvalidBox(0) => true
        _ => false
      },
    )
  }
}

///|
test "mixed-format input recognizes native wire bytes and enforces the byte budget" {
  let m = @token.issue(key=b"k", identifier=b"\xff\x00").restrict(b"\n")
  let v1 = @utf8.encode(@codec.encode_v1(m))
  let v2 = @codec.encode_v2(m)
  let json = @utf8.encode(@codec.encode_json(m))
  assert_true(@codec.encode(m, V1) == v1)
  assert_true(@codec.encode(m, V2) == v2)
  assert_true(@codec.encode(m, V2Json) == json)
  for wire in [v1, v2, json, b" \t\r\n" + json + b" "] {
    let size = wire.length()
    assert_true(@codec.decode(wire, max_bytes=size) == m)
    assert_true(
      try {
        ignore(@codec.decode(wire, max_bytes=size - 1))
        false
      } catch {
        InputTooLarge(actual, limit) => actual == size && limit == size - 1
        _ => false
      },
    )
  }
}

///|
test "format selection preserves parser failures" {
  for data in [b"\x02", b"\x02\x02\x80"] {
    assert_true(
      try {
        ignore(@codec.decode(data))
        false
      } catch {
        Truncated(_) => true
        _ => false
      },
    )
  }
  assert_true(
    try {
      ignore(@codec.decode(b"\xff", max_bytes=0))
      false
    } catch {
      InputTooLarge(1, 0) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(@codec.decode(b"\xff"))
      false
    } catch {
      BadText => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(@codec.decode(b""))
      false
    } catch {
      Truncated(0) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(@codec.decode(b"\t{"))
      false
    } catch {
      BadJson => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(@codec.decode(b"AA!"))
      false
    } catch {
      BadBase64 => true
      _ => false
    },
  )
}

///|
test "binary fields survive packet, varint and base64 size transitions" {
  for
    n in [
      0, 1, 2, 3, 15, 16, 31, 32, 55, 56, 63, 64, 65, 127, 128, 129, 255, 256, 16383,
      16384, 65519,
    ] {
    let id = Bytes::makei(n, i => (i * 73 + n).to_byte())
    let m = @token.issue(key=b"boundary", identifier=id, location=b"").restrict(
      b"",
    )
    for format in [@codec.V1, V2, V2Json] {
      let wire = @codec.encode(m, format)
      let decoded = @codec.decode(wire)
      assert_true(decoded == m)
      @verifier.verify(decoded, key=b"boundary", expected_identifier=id, exact=[
        b"",
      ])
    }
  }
  let too_long = @token.issue(key=b"k", identifier=Bytes::make(65520, 0))
  assert_true(
    try {
      ignore(@codec.encode(too_long, V1))
      false
    } catch {
      BadLength(0) => true
      _ => false
    },
  )
  for format in [@codec.V2, V2Json] {
    assert_true(@codec.decode(@codec.encode(too_long, format)) == too_long)
  }
}

///|
test "mixed storage keeps a bound discharge valid and an unbound one invalid" {
  let root = @token.issue(key=b"k", identifier=b"r").third_party(
    key=b"s",
    identifier=b"cid",
    nonce=Bytes::make(24, 8),
  )
  let d = @token.issue(key=b"s", identifier=b"cid").restrict(b"session")
  let bound = root.prepare_for_request(d)
  let formats = [@codec.V1, V2, V2Json]
  for a in formats {
    let r = @codec.decode(@codec.encode(root, a))
    for b in formats {
      let proof = @codec.decode(@codec.encode(bound, b))
      @verifier.verify(r, key=b"k", exact=[b"session"], discharges=[proof])
      let unbound = @codec.decode(@codec.encode(d, b))
      assert_true(
        try {
          @verifier.verify(r, key=b"k", exact=[b"session"], discharges=[unbound])
          false
        } catch {
          BadBinding => true
          _ => false
        },
      )
    }
  }
}
