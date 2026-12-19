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
