///|
test "raw and escaped unpaired surrogates cannot represent UTF-8 fields" {
  // Simulate individual UTF-16 units supplied by a JS caller.
  let high = String::make(1, (0xd800).unsafe_to_char())
  let low = String::make(1, (0xdc00).unsafe_to_char())
  let sig = "\"s\":\"01234567890123456789012345678901\""
  for
    bad in [
      high,
      low,
      high + high,
      low + high,
      high + "x" + low,
      "\\ud800",
      "\\udc00",
    ] {
    for
      doc in [
        "{\"v\":2,\"i\":\"\{bad}\",\"c\":[],\{sig}}",
        "{\"v\":2,\"i\":\"x\",\"l\":\"\{bad}\",\"c\":[],\{sig}}",
        "{\"v\":2,\"i\":\"x\",\"c\":[{\"i\":\"\{bad}\"}],\{sig}}",
        "{\"v\":2,\"i\":\"x\",\"c\":[{\"i\":\"x\",\"v\":\"\{bad}\"}],\{sig}}",
      ] {
      assert_true(invalid_json(doc))
    }
  }
}

///|
test "escaped and literal scalar values preserve exact bytes and signature" {
  let key = b"unicode"
  let id = @utf8.encode("🍵\u0000猫\u{fffd}")
  let m = @token.issue(key~, identifier=id).restrict(@utf8.encode("读📄"))
  for id_text in ["🍵\\u0000猫�", "\\ud83c\\udf75\\u0000\\u732b\\ufffd"] {
    let doc = "{\"v\":\"\\u0032\",\"\\u0069\":\"\{id_text}\",\"c\":[{\"i\":\"读\\ud83d\\udcc4\"}],\"s64\":\"\{@base64.encode(m.signature)}\"}"
    let actual = @codec.decode_json(doc)
    assert_true(actual == m)
    @verifier.verify(actual, key~, exact=[@utf8.encode("读📄")])
  }
}

///|
test "invalid UTF-8 is rejected as JSON text and preserved as binary data" {
  for
    data in [
      b"\xc0\x80", b"\x80", b"\xed\xa0\x80", b"\xf4\x90\x80\x80", b"\xe7\x8c",
    ] {
    let raw = b"{\"v\":2,\"i\":\"" +
      data +
      b"\",\"c\":[],\"s\":\"01234567890123456789012345678901\"}"
    assert_true(
      try {
        ignore(@codec.decode(raw))
        false
      } catch {
        BadText => true
        _ => false
      },
    )
    let key = b"binary"
    let m = @token.issue(key~, identifier=data).restrict(data)
    for mode in [@codec.Compact, Hex, Base64] {
      let restored = @codec.decode_json(@codec.encode_json(m, mode~))
      assert_true(restored == m)
      @verifier.verify(restored, key~, exact=[data])
    }
  }
}
