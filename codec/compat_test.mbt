///|
test "only explicit pymacaroons mode permits absent top-level v or c" {
  let m = @token.issue(key=b"k", identifier=b"id")
  let fields = "\"i\":\"id\",\"s64\":\"\{@base64.encode(m.signature)}\""
  for
    doc in [
      "{\{fields}}",
      "{\"v\":\"2\",\{fields}}",
      "{\"v\":2,\{fields}}",
      "{\{fields},\"c\":[]}",
    ] {
    assert_true(invalid_json(doc))
    assert_true(@codec.decode_json(doc, pymacaroons=true) == m)
    assert_true(@codec.decode(@utf8.encode(doc), pymacaroons=true) == m)
  }
}

///|
test "sparse JSON never relaxes types, duplicate detection, encoding or version" {
  let sig = "\"s\":\"01234567890123456789012345678901\""
  let fields = "\"i\":\"id\",\{sig}"
  for
    body in [
      "",
      "\"i\":\"id\"",
      sig,
      "\"i\":\"id\",\"s64\":\"!\"",
      "\{fields},\"v\":null",
      "\{fields},\"v\":\"1\"",
      "\{fields},\"v\":3",
      "\{fields},\"v\":2e0",
      "\{fields},\"v\":2.0",
      "\{fields},\"c\":null",
      "\{fields},\"c\":{}",
      "\{fields},\"c\":[{}]",
      "\{fields},\"c\":[],\"c\":[]",
      "\{fields},\"i64\":\"aWQ\"",
      "\{fields},\"unexpected\":true",
      "\"i64\":\"!!\",\{sig}",
    ] {
    assert_true(
      try {
        ignore(@codec.decode_json("{\{body}}", pymacaroons=true))
        false
      } catch {
        _ => true
      },
    )
  }
  for
    item in [
      "\"i64\":\"!\"", "\"i\":\"x\",\"v64\":\"!\"", "\"cid64\":\"!!!!\"", "\"i\":\"x\",\"vid64\":\"??\"",
      "\"i\":\"x\",\"v\":\"x\",\"v64\":\"eA\"", "\"i\":\"x\",\"l\":null",
    ] {
    for pymacaroons in [false, true] {
      let doc = "{\"v\":2,\{fields},\"c\":[{\{item}}]}"
      assert_true(
        try {
          ignore(@codec.decode_json(doc, pymacaroons~))
          false
        } catch {
          _ => true
        },
      )
    }
  }
}

///|
test "v2 accepts redundant varint groups including a ten-byte length" {
  let m = @token.issue(key=b"k", identifier=b"x").restrict(b"y")
  let wire = b"\x02\x82\x00\x81" +
    Bytes::make(8, 0x80) +
    b"\x00x\x00\x02\x81\x00y\x00\x00\x86\x00\xa0\x00" +
    m.signature
  let decoded = @codec.decode_v2(wire)
  assert_true(decoded == m)
  @verifier.verify(decoded, key=b"k", exact=[b"y"])
  assert_true(@codec.encode_v2(decoded) == @codec.encode_v2(m))
}

///|
test "v2 rejects invalid required fields, ordering, separators and overflowing varints" {
  let id = b"\x02\x01x"
  let loc = b"\x01\x01l"
  let head = b"\x02" + id + b"\x00"
  let sig = b"\x06\x20" + Bytes::make(32, 0)
  let eos = b"\x00"
  let vid = b"\x04\x01v"
  for
    wire in [
      b"\x02" + eos + eos + sig,
      b"\x02" + loc + eos + eos + sig,
      head + eos,
      b"\x02" + id + loc + eos + eos + sig,
      head + loc + vid + eos + eos + sig,
      head + id + loc + eos + eos + sig,
      head + id + vid + vid + eos + eos + sig,
      head + sig,
      head + id + eos + sig,
      head + id + vid + eos + sig,
      head + eos + sig + sig,
      head + eos + b"\x06\x1f" + Bytes::make(31, 0),
      head + eos + b"\x06\x21" + Bytes::make(33, 0),
      b"\x02\x02\x81" + Bytes::make(8, 0x80) + b"\x02x\x00\x00" + sig,
      b"\x02\x02\x81" + Bytes::make(9, 0x80) + b"\x00x\x00\x00" + sig,
      b"\x02\x82" + Bytes::make(8, 0x80) + b"\x02\x01x\x00\x00" + sig,
    ] {
    assert_true(invalid_v2(wire))
  }
}
