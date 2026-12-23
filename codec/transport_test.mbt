///|
test "pymacaroons v2 transport matches external third-party fixtures" {
  let root = @codec.decode_v2_base64(root_v2, max_chars=root_v2.length())
  let proof = @codec.decode_v2_base64(bound_v2)
  assert_eq(@codec.encode_v2_base64(root), root_v2)
  assert_eq(@codec.encode_v2_base64(proof), bound_v2)
  @verifier.verify(root, key=b"root-secret", exact=[b"read", b"fresh"], discharges=[
    proof,
  ])
}

///|
test "v2 transport accepts both alphabets and rejects invalid envelopes" {
  let m = @token.issue(key=b"k", identifier=b"\xff\xfb\xff\xfa")
  let raw = @codec.encode_v2(m)
  for url_safe in [true, false] {
    for padding in [true, false] {
      let wire = @base64.encode(raw, url_safe~, padding~)
      assert_true(@codec.decode_v2_base64(wire) == m)
    }
  }
  for wire in ["A", "AA+_", "AB==", "YWJj ", "YQ==="] {
    assert_true(
      try {
        ignore(@codec.decode_v2_base64(wire))
        false
      } catch {
        BadBase64 => true
        _ => false
      },
    )
  }
  assert_true(
    try {
      ignore(@codec.decode_v2_base64("????", max_chars=3))
      false
    } catch {
      InputTooLarge(4, 3) => true
      _ => false
    },
  )
}

///|
test "v2 transport refuses v1 and never changes mixed record detection" {
  assert_true(
    try {
      ignore(@codec.decode_v2_base64(root_v1))
      false
    } catch {
      BadTag(0) => true
      _ => false
    },
  )
  assert_true(@codec.decode(@utf8.encode(root_v1)) == @codec.decode_v1(root_v1))
  assert_true(
    try {
      ignore(@codec.decode(@utf8.encode(root_v2)))
      false
    } catch {
      _ => true
    },
  )
}
