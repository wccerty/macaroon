///|
/// Salsa20 quarter round, indexed in column or row order.
fn quarter(
  x : Array[UInt32],
  a : Int32,
  b : Int32,
  c : Int32,
  d : Int32,
) -> Unit {
  x[b] = x[b] ^ rotr(x[a] + x[d], 25)
  x[c] = x[c] ^ rotr(x[b] + x[a], 23)
  x[d] = x[d] ^ rotr(x[c] + x[b], 19)
  x[a] = x[a] ^ rotr(x[d] + x[c], 14)
}

///|
fn le(b : Bytes, p : Int32) -> UInt32 {
  b[p].to_uint() |
  (b[p + 1].to_uint() << 8) |
  (b[p + 2].to_uint() << 16) |
  (b[p + 3].to_uint() << 24)
}

///|
fn salsa(key : Bytes, input : Bytes, subkey~ : Bool) -> Bytes {
  let start : Array[UInt32] = [
    0x61707865,
    le(key, 0),
    le(key, 4),
    le(key, 8),
    le(key, 12),
    0x3320646e,
    le(input, 0),
    le(input, 4),
    le(input, 8),
    le(input, 12),
    0x79622d32,
    le(key, 16),
    le(key, 20),
    le(key, 24),
    le(key, 28),
    0x6b206574,
  ]
  let x = start.copy()
  for _ in 0..<10 {
    quarter(x, 0, 4, 8, 12)
    quarter(x, 5, 9, 13, 1)
    quarter(x, 10, 14, 2, 6)
    quarter(x, 15, 3, 7, 11)
    quarter(x, 0, 1, 2, 3)
    quarter(x, 5, 6, 7, 4)
    quarter(x, 10, 11, 8, 9)
    quarter(x, 15, 12, 13, 14)
  }
  let out = @buffer.Buffer()
  if subkey {
    for i in [0, 5, 10, 15, 6, 7, 8, 9] {
      out.write_uint_le(x[i])
    }
  } else {
    for i in 0..<16 {
      out.write_uint_le(x[i] + start[i])
    }
  }
  out.to_bytes()
}

///|
/// The 32-byte caveat key fits in the second half of block zero.
fn stream(key : Bytes, nonce : Bytes) -> Bytes {
  let sub = salsa(key, nonce, subkey=true)
  salsa(sub, nonce[16:24].to_owned() + Bytes::make(8, 0), subkey=false)
}

///|
let mask : UInt64 = 0x3ffffff

///|
fn limbs(b : Bytes, p : Int32) -> Array[UInt64] {
  [
    le(b, p).to_uint64() & mask,
    (le(b, p + 3) >> 2).to_uint64() & mask,
    (le(b, p + 6) >> 4).to_uint64() & mask,
    (le(b, p + 9) >> 6).to_uint64() & mask,
    (le(b, p + 12) >> 8).to_uint64(),
  ]
}

///|
/// Poly1305 for exactly two full blocks. Reduce in base 2^26, folding
/// every carry out of limb four back into limb zero with 2^130 = 5 mod p.
fn tag(block : Bytes, cipher : Bytes) -> Bytes {
  let r = limbs(
    Bytes::makei(16, i => {
      let v = block[i]
      if i % 4 == 3 {
        v & 0x0f
      } else if i > 0 && i % 4 == 0 {
        v & 0xfc
      } else {
        v
      }
    }),
    0,
  )
  let h : Array[UInt64] = Array::make(5, 0)
  for p in [0, 16] {
    let m = limbs(cipher, p)
    m[4] += 0x1000000
    let product : Array[UInt64] = Array::make(5, 0)
    for i in 0..<5 {
      for j in 0..<5 {
        let v = (h[i] + m[i]) * r[j]
        if i + j < 5 {
          product[i + j] += v
        } else {
          product[i + j - 5] += 5 * v
        }
      }
    }
    let mut carry : UInt64 = 0
    for i in 0..<5 {
      let v = product[i] + carry
      h[i] = v & mask
      carry = v >> 26
    }
    h[0] += carry * 5
  }
  // Two fixed passes normalize even a carry that ripples through all limbs.
  for _ in 0..<2 {
    for i in 0..<4 {
      h[i + 1] += h[i] >> 26
      h[i] = h[i] & mask
    }
    h[0] += (h[4] >> 26) * 5
    h[4] = h[4] & mask
  }
  // Conditionally subtract p by adding 5 and checking for bit 130.
  let reduced = h.copy()
  let mut carry : UInt64 = 5
  for i in 0..<5 {
    let v = h[i] + carry
    reduced[i] = v & mask
    carry = v >> 26
  }
  let select : UInt64 = 0 - carry
  for i in 0..<5 {
    h[i] = h[i] ^ ((h[i] ^ reduced[i]) & select)
  }
  let out = @buffer.Buffer()
  carry = 0
  for i in 0..<4 {
    let word = ((h[i] >> (6 * i)) | (h[i + 1] << (26 - 6 * i))) & 0xffffffff
    let sum = word + le(block, 16 + 4 * i).to_uint64() + carry
    out.write_uint_le(sum.to_uint())
    carry = sum >> 32
  }
  out.to_bytes()
}

///|
/// XSalsa20-Poly1305. The caller supplies a fresh 24-byte random nonce.
/// Both keys must be 32 bytes. Return a 72-byte VID (nonce, tag, ciphertext)
/// or None for an invalid input length.
pub fn seal(key : Bytes, nonce : Bytes, derived : Bytes) -> Bytes? {
  guard key.length() == 32 && nonce.length() == 24 && derived.length() == 32 else {
    return None
  }
  let block = stream(key, nonce)
  let cipher = Bytes::makei(32, i => derived[i] ^ block[32 + i])
  Some(nonce + tag(block, cipher) + cipher)
}

///|
/// Authenticate a 72-byte VID using the 32-byte pre-caveat signature.
/// Return the derived key, or None for invalid lengths or failed authentication.
pub fn unseal(key : Bytes, vid : Bytes) -> Bytes? {
  guard key.length() == 32 && vid.length() == 72 else { return None }
  let block = stream(key, vid[:24].to_owned())
  let cipher = vid[40:].to_owned()
  guard equal(tag(block, cipher), vid[24:40].to_owned()) else { return None }
  Some(Bytes::makei(32, i => cipher[i] ^ block[32 + i]))
}
