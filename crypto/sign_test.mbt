///|
test "RFC 4231 HMAC-SHA256 short and long keys" {
  assert_eq(
    @hex.encode(@crypto.hmac(Bytes::make(20, 0x0b), b"Hi There")),
    "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7",
  )
  assert_eq(
    @hex.encode(
      @crypto.hmac(
        Bytes::make(131, 0xaa),
        b"Test Using Larger Than Block-Size Key - Hash Key First",
      ),
    ),
    "60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54",
  )
}

///|
test "bank example derived signing key and initial signature" {
  let key = @crypto.derive_key(
    b"this is our super secret key; only we should know it",
  )
  assert_eq(
    @hex.encode(key),
    "a96173391e6bfa0356bbf095621b8af1510968e770e4d27d62109b7dc374814b",
  )
  assert_eq(
    @hex.encode(@crypto.hmac(key, b"we used our secret key")),
    "e3d9e02908526c4c0039ae15114115d97fdd68bf2ba379b342aaf0f617d0552f",
  )
}
