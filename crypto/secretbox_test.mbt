///|
test "libsodium secretbox, incrementing nonce, key and plaintext" {
  let key = Bytes::makei(32, i => i.to_byte())
  let nonce = Bytes::makei(24, i => i.to_byte())
  let msg = Bytes::makei(32, i => (32 + i).to_byte())
  let vid = @hex.decode(
    "000102030405060708090a0b0c0d0e0f1011121314151617fa51b5d3f25183acb7ba5602be005ea87ede1a6ce3ef84379315a51544a264b8629474ecb81009d82f9b5daf69fa9fde",
  )
  assert_true(@crypto.seal(key, nonce, msg) == Some(vid))
  assert_true(@crypto.unseal(key, vid) == Some(msg))
  for p in 0..<72 {
    let bad = Bytes::makei(72, i => if i == p { vid[i] ^ 1 } else { vid[i] })
    assert_true(@crypto.unseal(key, bad) is None)
  }
  assert_true(@crypto.unseal(key, b"") is None)
  assert_true(@crypto.seal(key, b"", msg) is None)
}

///|
/// A reproducible transcript computed independently with libsodium secretbox
/// (nonce || MAC || ciphertext) and HMAC-SHA256. Every output feeds the next case.
test "512 chained secretboxes agree with the libsodium transcript" {
  let mut state = b"cross-check"
  for _ in 0..<512 {
    let key = @crypto.hmac(state, b"key")
    let nonce = @crypto.hmac(state, b"nonce")[:24].to_owned()
    let message = @crypto.hmac(state, b"message")
    guard @crypto.seal(key, nonce, message) is Some(box) else { fail("seal") }
    assert_true(@crypto.unseal(key, box) == Some(message))
    state = @crypto.hmac(state, box)
  }
  assert_eq(
    @hex.encode(state),
    "4a38a9cb9092c210d7c98f98bfb9cd18746beea4c2c841ce3be526780178f0de",
  )
}

///|
test "secretbox dimensions and key mismatches fail closed" {
  let key = Bytes::make(32, 1)
  let msg = Bytes::make(32, 2)
  let nonce = Bytes::make(24, 3)
  guard @crypto.seal(key, nonce, msg) is Some(box) else { fail("seal") }
  for size in [0, 1, 31, 33, 64] {
    let wrong = Bytes::make(size, 1)
    assert_true(@crypto.seal(wrong, nonce, msg) is None)
    assert_true(@crypto.seal(key, nonce, wrong) is None)
    assert_true(@crypto.unseal(wrong, box) is None)
    assert_false(@crypto.equal(key, wrong))
  }
  assert_true(@crypto.unseal(msg, box) is None)
}
