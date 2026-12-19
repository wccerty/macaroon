///|
test "libmacaroons README bank account, zero nonce fixture only" {
  let key = b"this is a different super-secret key; never use the same secret twice"
  let account = @token.issue(
    key~,
    identifier=b"we used our other secret key",
    location=b"http://mybank/",
  ).restrict(b"account = 3735928559")
  assert_eq(
    @hex.encode(account.signature),
    "1434e674ad84fdfdc9bc1aa00785325c8b6d57341fc7ce200ba4680c80786dda",
  )
  let secret = b"4; guaranteed random by a fair toss of the dice"
  let cid = b"this was how we remind auth of key/pred"
  let root = account.third_party(
    location=b"http://auth.mybank/",
    key=secret,
    identifier=cid,
    nonce=Bytes::make(24, 0),
  )
  assert_eq(account.caveats.length(), 1)
  guard root.caveats[1].vid is Some(vid) else { fail("missing VID") }
  assert_eq(
    @base64.encode(vid, url_safe=true, padding=false),
    "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA027FAuBYhtHwJ58FX6UlVNFtFsGxQHS7uD_w_dedwv4Jjw7UorCREw5rXbRqIKhr",
  )
  assert_eq(
    @hex.encode(root.signature),
    "d27db2fd1f22760e4c3dae8137e2d8fc1df6c0741c18aed4b97256bf78d1f55c",
  )
  let d = @token.issue(
    location=b"http://auth.mybank/",
    key=secret,
    identifier=cid,
  ).restrict(b"time < 2020-01-01T00:00")
  assert_eq(
    @hex.encode(d.signature),
    "2ed1049876e9d5840950274b579b0770317df54d338d9d3039c7c67d0d91d63c",
  )
  assert_eq(
    @hex.encode(root.prepare_for_request(d).signature),
    "d115ef1c133b1126978d5ab27f69d99ba9d0468cd6c1b7e47b8c1c59019cb019",
  )
  assert_true(
    try {
      ignore(account.third_party(key=secret, identifier=cid, nonce=b""))
      false
    } catch {
      InvalidNonceLength => true
      _ => false
    },
  )
}
