///|
/// Near misses may round to 2.0 in binary64. Compare the original version token.
test "reject approximate or non-integral version numbers" {
  for
    version in [
      "2.0000000000000001", "1.99999999999999999", "20000000000000001e-16", "2.01",
      "2.0", "2e0", "\"02\"",
    ] {
    let doc = "{\"v\":\{version},\"i\":\"id\",\"c\":[],\"s\":\"01234567890123456789012345678901\"}"
    assert_true(
      try {
        ignore(@codec.decode_json(doc))
        false
      } catch {
        BadField("v") => true
        _ => false
      },
    )
  }
}

///|
test "both documented version tokens preserve the same macaroon" {
  let m = @token.issue(key=b"k", identifier=b"x")
  for version in ["2", "\"2\""] {
    let doc = "{\"v\":\{version},\"i\":\"x\",\"c\":[],\"s64\":\"\{@base64.encode(m.signature)}\"}"
    assert_true(@codec.decode_json(doc) == m)
  }
}
