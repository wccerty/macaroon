///|
test "batch attenuation matches sequential signatures and owns its input" {
  let root = @token.issue(key=b"k", identifier=b"id").third_party(
    key=b"s",
    identifier=b"d",
    nonce=Bytes::make(24, 5),
  )
  let items = [b"skip", b"", b"\xff", b"check", b"check", b"end"]
  let batch = root.restrict_all(items[1:5])
  items.clear()
  assert_true(
    batch ==
    root.restrict(b"").restrict(b"\xff").restrict(b"check").restrict(b"check"),
  )
  assert_true(root.restrict_all([]) == root)
  assert_eq(root.caveats.length(), 1)
}

///|
test "large batch preserves condition order without altering the base" {
  let root = @token.issue(key=b"k", identifier=b"id").restrict(b"original")
  let items = Array::makei(128, i => Bytes::make(1, i.to_byte()))
  let mut expected = root
  for item in items {
    expected = expected.restrict(item)
  }
  assert_true(root.restrict_all(items) == expected)
  assert_eq(root.caveats.length(), 1)
}
