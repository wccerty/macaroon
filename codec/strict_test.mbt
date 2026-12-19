///|
fn invalid_json(s : String) -> Bool {
  try {
    ignore(@codec.decode_json(s))
    false
  } catch {
    _ => true
  }
}

///|
fn invalid_v1(packet : Bytes) -> Bool {
  try {
    ignore(@codec.decode_v1(@base64.encode(packet)))
    false
  } catch {
    _ => true
  }
}

///|
fn invalid_v2(wire : Bytes) -> Bool {
  try {
    ignore(@codec.decode_v2(wire))
    false
  } catch {
    _ => true
  }
}

///|
test "format.txt identifier alternatives at root and caveat" {
  for
    field in [
      "\"i\":\"Ou?T\"", "\"i64\":\"T3U/VA==\"", "\"i64\":\"T3U_VA==\"", "\"i64\":\"T3U/VA\"",
      "\"i64\":\"T3U_VA\"", "\"ihex\":\"4f753F54\"", "\"i16\":\"4F753f54\"",
    ] {
    let m = @codec.decode_json(
      "{\"v\":\"2\",\{field},\"c\":[{\{field}}],\"s\":\"01234567890123456789012345678901\"}",
    )
    assert_true(
      m.identifier == b"Ou?T" && m.caveats[0].identifier == m.identifier,
    )
  }
}

///|
test "Base64 alphabets and padding for identifier, signature and VID" {
  for url_safe in [true, false] {
    for padding in [true, false] {
      let raw = Bytes::makei(32, i => if i % 2 == 0 { 0xfb } else { 0xff })
      let data = @base64.encode(raw, url_safe~, padding~)
      let doc = "{\"v\":2,\"i64\":\"\{data}\",\"c\":[{\"i64\":\"\{data}\",\"v64\":\"\{data}\"}],\"s64\":\"\{data}\"}"
      let m = @codec.decode_json(doc)
      assert_true(
        m.signature == raw &&
        m.identifier == raw &&
        m.caveats[0].vid == Some(raw) &&
        m.caveats[0].identifier == raw,
      )
    }
  }
}

///|
test "UTF-8, BOM, escaped control bytes and non-BMP identifiers" {
  let doc = "{\"v\":2,\"i\":\"\\ufeff猫\\u0000🍵\",\"c\":[{\"i\":\"x\",\"v\":\"猫\"}],\"s\":\"01234567890123456789012345678901\"}"
  let m = @codec.decode_json(doc)
  assert_true(m.identifier == @utf8.encode("\u{feff}猫\u0000🍵"))
  assert_true(m.caveats[0].vid == Some(@utf8.encode("猫")))
  assert_true(@codec.decode_json(@codec.encode_json(m)) == m)
}

///|
test "reject duplicate or conflicting forms even if values agree" {
  let sig = "\"s\":\"01234567890123456789012345678901\""
  for
    fields in [
      "\"i\":\"a\",\"i64\":\"YQ\"", "\"i\":\"a\",\"ihex\":\"61\"", "\"i16\":\"61\",\"i64\":\"YQ==\"",
      "\"i\":\"a\",\"i\":\"a\"", "\"i\":\"a\",\"\\u0069\":\"a\"", "\"i\":\"a\",\"s64\":\"YQ\"",
      "\"i\":\"a\",\"shex\":\"00\"", "\"i\":\"a\",\"v\":2",
    ] {
    assert_true(invalid_json("{\"v\":2,\{fields},\"c\":[],\{sig}}"))
  }
  for
    fields in [
      "\"i\":\"a\",\"i64\":\"YQ\"", "\"i\":\"a\",\"v64\":\"YQ\",\"v\":\"a\"", "\"i\":\"a\",\"vhex\":\"61\",\"v16\":\"61\"",
      "\"i\":\"a\",\"l\":\"x\",\"l\":\"x\"",
    ] {
    assert_true(
      invalid_json("{\"v\":2,\"i\":\"a\",\"c\":[{\{fields}}],\{sig}}"),
    )
  }
}

///|
test "reject illegal base64, invalid hex and non-string binary values" {
  for
    v in [
      "!", "A", "A===", "=YQ=", "YQ=", "YQ===", "Y Q", "YQ\n", "AA+_", "AB==", "☃",
    ] {
    let s = Json::string(v).stringify()
    assert_true(
      invalid_json(
        "{\"v\":2,\"i64\":\{s},\"c\":[],\"s\":\"01234567890123456789012345678901\"}",
      ),
    )
  }
  for
    field in [
      "\"ihex\":\"fg\"", "\"i16\":\"a\"", "\"ihex\":\"00 0\"", "\"i\":1", "\"i\":null",
      "\"i64\":[]",
    ] {
    assert_true(
      invalid_json(
        "{\"v\":2,\{field},\"c\":[],\"s\":\"01234567890123456789012345678901\"}",
      ),
    )
  }
}

///|
test "reject missing fields, unknown names, malformed caveats and wrong versions" {
  let sig = "\"s\":\"01234567890123456789012345678901\""
  for
    doc in [
      "[]",
      "null",
      "{",
      "{}",
      "{\"i\":\"a\",\"c\":[],\{sig}}",
      "{\"v\":1,\"i\":\"a\",\"c\":[],\{sig}}",
      "{\"v\":2,\"c\":[],\{sig}}",
      "{\"v\":2,\"i\":\"a\",\{sig}}",
      "{\"v\":2,\"i\":\"a\",\"c\":[]}",
      "{\"v\":2,\"i\":\"a\",\"c\":[],\"s\":\"x\"}",
      "{\"v\":2,\"i\":\"a\",\"c\":[],\"x\":0,\{sig}}",
      "{\"v\":2,\"i\":\"a\",\"c\":{},\{sig}}",
      "{\"v\":2,\"i\":\"a\",\"c\":[{}],\{sig}}",
      "{\"v\":2,\"i\":\"a\",\"c\":[1],\{sig}}",
      "{\"v\":2,\"i\":\"a\",\"c\":[{\"i\":\"x\",\"z\":0}],\{sig}}",
    ] {
    assert_true(invalid_json(doc))
  }
}

///|
test "third-party binary fields, multibyte lengths and embedded newlines survive all paths" {
  let cid = Bytes::makei(260, i => i.to_byte())
  let root = @token.issue(key=b"root", identifier=b"\xff\n\x00", location=b"")
    .restrict(b"\n")
    .third_party(
      key=b"key",
      identifier=cid,
      location=b"auth",
      nonce=Bytes::makei(24, i => i.to_byte()),
    )
  let proof = root.prepare_for_request(@token.issue(key=b"key", identifier=cid))
  for m in [root, proof] {
    for
      value in [
        @codec.decode_v1(@codec.encode_v1(m)),
        @codec.decode_v2(@codec.encode_v2(m)),
        @codec.decode_json(@codec.encode_json(m)),
      ] {
      assert_true(value == m)
      assert_true(@codec.decode_v1(@codec.encode_v1(value)) == m)
      assert_true(@codec.decode_v2(@codec.encode_v2(value)) == m)
      for mode in [@codec.Hex, Base64, Compact] {
        assert_true(@codec.decode_json(@codec.encode_json(value, mode~)) == m)
      }
    }
  }
  @verifier.verify(
    @codec.decode_json(@codec.encode_json(root, mode=Hex)),
    key=b"root",
    exact=[b"\n"],
    discharges=[@codec.decode_v2(@codec.encode_v2(proof))],
  )
}

///|
test "every proper packet prefix and trailing byte is rejected" {
  let m = @token.issue(key=b"k", identifier=b"id", location=b"x")
    .restrict(b"cond")
    .third_party(key=b"q", identifier=b"t", nonce=Bytes::make(24, 7))
  let a = @base64.decode(@codec.encode_v1(m), url_safe=true)
  let b = @codec.encode_v2(m)
  for i in 0..<a.length() {
    assert_true(invalid_v1(a[:i].to_owned()))
  }
  for i in 0..<b.length() {
    assert_true(invalid_v2(b[:i].to_owned()))
  }
  assert_true(invalid_v1(a + b"x"))
  assert_true(invalid_v2(b + b"x"))
}

///|
test "v1 malformed prefixes, repeated packets, bad terminators and overlong output" {
  let id = b"0011identifier x\n"
  let sig = b"002fsignature " + Bytes::make(32, 0) + b"\n"
  for
    body in [
      b"0000",
      b"ffff",
      b"00G0",
      b"0006 \n",
      b"0011identifier x!",
      b"0011identifiex x\n",
      id + id,
      id + b"000avid x\n",
      id + b"000acid x\n000avid a\n000avid b\n",
      id + sig,
    ] {
    assert_true(invalid_v1(body + sig))
  }
  let huge = @token.issue(key=b"k", identifier=Bytes::make(65536, 0))
  assert_true(
    try {
      ignore(@codec.encode_v1(huge))
      false
    } catch {
      BadLength(_) => true
      _ => false
    },
  )
}

///|
test "v2 invalid tags, length overflow, duplicate fields, misplaced EOS" {
  let sig = b"\x06\x20" + Bytes::make(32, 0)
  let header = b"\x02\x02\x01x\x00"
  for
    data in [
      b"\x01",
      b"\x02\x03\x00\x00\x00",
      b"\x02\x02\xff\xff\xff\xff\x7f",
      b"\x02\x02\x80\x80\x80\x80\x10",
      b"\x02\x02" + Bytes::make(10, 0x80),
      b"\x02\x02\x00\x02\x00\x00\x00",
      b"\x02\x01\x00\x01\x00\x02\x00\x00\x00",
      header + b"\x04\x00\x00\x00",
      header + b"\x02\x00\x04\x00\x04\x00\x00\x00",
      header + b"\x80\x00",
      header + b"\x00" + sig,
    ] {
    assert_true(invalid_v2(data + sig))
  }
  assert_true(invalid_v2(header + b"\x00\x06\x01x"))
}
