///|
fn rejects_packets(packets : Bytes) -> Bool {
  try {
    ignore(@codec.decode_v1(@base64.encode(packets)))
    false
  } catch {
    _ => true
  }
}

///|
test "v1 cid cl vid and cid vid cl yield the same authenticated grant" {
  let root = @token.issue(key=b"k", identifier=b"r")
    .third_party(
      key=b"secret",
      identifier=b"C",
      location=b"xy",
      nonce=Bytes::makei(24, i => i.to_byte()),
    )
    .restrict(b"read")
  let proof = root.prepare_for_request(
    @token.issue(key=b"secret", identifier=b"C"),
  )
  let header = b"0011identifier r\n000acid C\n"
  guard root.caveats[0].vid is Some(box) else { fail("expected box") }
  let vid = b"0051vid " + box + b"\n"
  let cl = b"000acl xy\n"
  let trailer = b"000dcid read\n002fsignature " + root.signature + b"\n"
  let raw = header + vid + cl + trailer
  assert_true(@base64.decode(@codec.encode_v1(root), url_safe=true) == raw)
  for packets in [raw, header + cl + vid + trailer] {
    let m = @codec.decode_v1(@base64.encode(packets))
    assert_true(m == root)
    @verifier.verify(m, key=b"k", exact=[b"read"], discharges=[proof])
    assert_eq(@codec.encode_v1(m), @codec.encode_v1(root))
  }
}

///|
test "v1 optional fields require a CID, may occur only once, and reset per caveat" {
  let head = b"0011identifier r\n"
  let cid = b"000acid C\n"
  let cl = b"000acl xy\n"
  let vid = b"0051vid " + Bytes::make(72, 0) + b"\n"
  let tail = b"002fsignature " + Bytes::make(32, 0) + b"\n"
  let d = @codec.decode_v1(
    @base64.encode(head + cid + cl + vid + cid + vid + cl + tail),
  )
  assert_eq(d.caveats.length(), 2)
  assert_true(d.caveats[0] == d.caveats[1])
  for
    bad in [
      cl,
      vid,
      cl + cid,
      vid + cid,
      cid + cl + cl,
      cid + vid + vid,
      cid + cl + vid + cl,
      cid + vid + cl + vid,
      cid + b"0008cl \n" + cl,
      cid + b"0009vid \n" + vid,
      cid + head,
    ] {
    assert_true(rejects_packets(head + bad + tail))
  }
}

///|
test "v1 Base64 alphabets and optional padding, no mixed or damaged envelope" {
  let m = @token.issue(key=b"root", identifier=b"\xfb\xff\xff\xff")
  let bytes = @base64.decode(@codec.encode_v1(m), url_safe=true)
  let standard = @base64.encode(bytes, padding=true)
  assert_true(standard.contains("/") && standard.contains("="))
  for url_safe in [true, false] {
    for padding in [true, false] {
      assert_true(
        @codec.decode_v1(@base64.encode(bytes, padding~, url_safe~)) == m,
      )
    }
  }
  for
    bad in [
      standard + "=",
      standard + "!",
      standard.replace(old="/", new="_"),
      " " + standard,
      standard + "A",
      "A===",
      "A?==",
    ] {
    assert_true(
      try {
        ignore(@codec.decode_v1(bad))
        false
      } catch {
        BadBase64 => true
        _ => false
      },
    )
  }
}

///|
test "v1 signatures must be exactly 32 raw bytes and end the stream" {
  let header = b"0011identifier r\n"
  let packet = b"002fsignature " + Bytes::make(32, 0) + b"\n"
  for
    bad in [
      b"004fsignature " + Bytes::make(64, 0x61) + b"\n",
      b"002esignature " + Bytes::make(31, 0) + b"\n",
      packet + b"000acid x\n",
      packet + packet,
      b"002fsignature " + Bytes::make(32, 0) + b"!",
      b"0030signature " + Bytes::make(32, 0) + b"\n",
    ] {
    assert_true(rejects_packets(header + bad))
  }
}

///|
test "libmacaroons v1 emits a location packet even when no routing hint exists" {
  let key = b"moon-root-key"
  let base = @token.issue(key~, identifier=b"report-7")
  let root = base
    .restrict(b"method = GET")
    .third_party(
      key=b"moon-shared",
      identifier=b"session-19",
      location=b"mfa-service",
      nonce=Bytes::makei(24, i => i.to_byte()),
    )
  let plain = @token.issue(key=b"moon-shared", identifier=b"session-19").restrict(
    b"mfa = ok",
  )
  let bound = root.prepare_for_request(plain)
  fn send(m : @token.Macaroon) -> @token.Macaroon raise {
    let ordinary = @codec.encode_v1(m)
    let wire = @codec.encode_v1(m, libmacaroons=true)
    assert_true(
      @base64.decode(wire, url_safe=true) ==
      b"000elocation \n" + @base64.decode(ordinary, url_safe=true),
    )
    let received = @codec.decode_v1(wire)
    assert_true(received == { ..m, location: Some(b""), })
    assert_true(@codec.decode_v1(ordinary) == m)
    assert_eq(@codec.encode_v1(received, libmacaroons=true), wire)
    return received
  }
  @verifier.verify(send(base), key~)
  let grant = send(root)
  let facts = [b"method = GET", b"mfa = ok"]
  @verifier.verify(grant, key~, exact=facts, discharges=[send(bound)])
  let unbound = send(plain)
  assert_true(
    try {
      @verifier.verify(grant, key~, exact=facts, discharges=[unbound])
      false
    } catch {
      BadBinding => true
      _ => false
    },
  )
  let located = @token.issue(key~, identifier=b"report-7", location=b"reports")
  assert_eq(
    @codec.encode_v1(located, libmacaroons=true),
    @codec.encode_v1(located),
  )
}
