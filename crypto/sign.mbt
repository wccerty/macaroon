// FIPS 180-4, section 4.2.2. The fractional cube roots of the first 64 primes.

///|
let k : Array[UInt32] = [
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4,
  0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe,
  0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f,
  0x4a7484aa, 0x5cb0a9dc, 0x76f988da, 0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
  0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc,
  0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
  0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070, 0x19a4c116,
  0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7,
  0xc67178f2,
]

///|
fn rotr(x : UInt32, n : Int32) -> UInt32 {
  (x >> n) | (x << (32 - n))
}

///|
fn sha256(msg : Bytes) -> Bytes {
  let state : Array[UInt32] = [
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab,
    0x5be0cd19,
  ]
  let n = msg.length()
  let data = @buffer.from_bytes(msg)
  data.write_byte(0x80)
  while data.length() % 64 != 56 {
    data.write_byte(0)
  }
  data.write_uint64_be(n.to_uint64() << 3)
  let bytes = data.to_bytes()
  let w = Array::make(64, 0U)
  for off = 0; off < bytes.length(); off = off + 64 {
    for i in 0..<16 {
      let p = off + i * 4
      w[i] = (bytes[p].to_uint() << 24) |
        (bytes[p + 1].to_uint() << 16) |
        (bytes[p + 2].to_uint() << 8) |
        bytes[p + 3].to_uint()
    }
    for i in 16..<64 {
      let x = w[i - 15]
      let y = w[i - 2]
      w[i] = w[i - 16] +
        (rotr(x, 7) ^ rotr(x, 18) ^ (x >> 3)) +
        w[i - 7] +
        (rotr(y, 17) ^ rotr(y, 19) ^ (y >> 10))
    }
    let work = state.copy()
    for i in 0..<64 {
      let a = work[0]
      let b = work[1]
      let c = work[2]
      let e = work[4]
      let f = work[5]
      let g = work[6]
      let t = work[7] +
        (rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)) +
        (g ^ (e & (f ^ g))) +
        k[i] +
        w[i]
      let u = (rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)) +
        ((a & b) ^ (c & (a ^ b)))
      for j = 7; j > 0; j = j - 1 {
        work[j] = work[j - 1]
      }
      work[4] += t
      work[0] = t + u
    }
    for i in 0..<8 {
      state[i] += work[i]
    }
  }
  let out = @buffer.Buffer()
  for x in state {
    out.write_uint_be(x)
  }
  out.to_bytes()
}

///|
/// Compute HMAC-SHA256 over raw bytes, returning a 32-byte tag.
/// The key is used directly, without Macaroon key derivation.
pub fn hmac(key : Bytes, data : Bytes) -> Bytes {
  let key = if key.length() > 64 { sha256(key) } else { key }
  let pad = key + Bytes::make(64 - key.length(), 0)
  let inner = Bytes::makei(64, i => pad[i] ^ 0x36)
  let outer = Bytes::makei(64, i => pad[i] ^ 0x5c)
  sha256(outer + sha256(inner + data))
}

///|
/// Derive the 32-byte signing key from a raw root or third-party secret.
/// The high-level token and verifier APIs already perform this step.
pub fn derive_key(key : Bytes) -> Bytes {
  hmac(b"macaroons-key-generator", key)
}

///|
/// Authenticate two ordered inputs using the Macaroons nested HMAC construction.
pub fn hash2(key : Bytes, first : Bytes, second : Bytes) -> Bytes {
  hmac(key, hmac(key, first) + hmac(key, second))
}

///|
/// Compare every byte for fixed-length tags and signatures.
pub fn equal(a : Bytes, b : Bytes) -> Bool {
  guard a.length() == b.length() else { return false }
  let mut diff = 0
  for i in 0..<a.length() {
    diff = diff | (a[i] ^ b[i]).to_int()
  }
  diff == 0
}
