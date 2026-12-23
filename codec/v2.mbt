///|
/// Wrap one raw v2 record in unpadded Base64url, as used by pymacaroons.
pub fn encode_v2_base64(m : @token.Macaroon) -> String raise WireError {
  b64(encode_v2(m))
}

///|
/// Read a Base64 or Base64url transport envelope containing raw v2 bytes.
/// The optional limit counts encoded ASCII characters including padding.
/// This explicit entry point leaves v1 detection in decode unchanged.
pub fn decode_v2_base64(
  wire : String,
  max_chars? : Int32,
) -> @token.Macaroon raise WireError {
  if max_chars is Some(limit) && wire.length() > limit {
    raise InputTooLarge(wire.length(), limit)
  }
  decode_v2(unbase(wire))
}

///|
fn field(out : @buffer.Buffer, tag : Byte, data : Bytes) -> Unit {
  out.write_byte(tag)
  out.write_leb128(data.length().reinterpret_as_uint())
  out.write_bytesview(data)
}

///|
/// Encode raw v2 bytes with shortest-form varints and a 32-byte signature.
/// No Base64 transport wrapper is added.
pub fn encode_v2(m : @token.Macaroon) -> Bytes raise WireError {
  let out = @buffer.Buffer()
  out.write_byte(2)
  if m.location is Some(l) {
    field(out, 1, l)
  }
  field(out, 2, m.identifier)
  out.write_byte(0)
  for c in m.caveats {
    if c.location is Some(l) {
      field(out, 1, l)
    }
    field(out, 2, c.identifier)
    if c.vid is Some(v) {
      field(out, 4, v)
    }
    out.write_byte(0)
  }
  out.write_byte(0)
  field(out, 6, signature(m.signature))
  out.to_bytes()
}

///|
/// Lengths and field types larger than a MoonBit buffer cannot fit here.
/// Bound the high bits before shifting, including on 32-bit backends.
fn Reader::varint(self : Reader) -> Int32 raise WireError {
  let start = self.pos
  let mut n = 0
  for i in 0..<10 {
    guard self.data.get(self.pos) is Some(b) else { raise Truncated(self.pos) }
    self.pos += 1
    let low = b.to_int() & 127
    guard !((i == 4 && low > 7) || (i > 4 && low != 0)) else {
      raise BadLength(start)
    }
    if i <= 4 {
      n = n | (low << (7 * i))
    }
    if b < 128 {
      return n
    }
  }
  raise BadLength(start)
}

///|
fn Reader::tag(self : Reader) -> Int32 raise WireError {
  let start = self.pos
  self.tag_at = start
  let n = self.varint()
  guard n != 0 || self.pos == start + 1 else { raise BadTag(start) }
  n
}

///|
fn Reader::value(self : Reader) -> Bytes raise WireError {
  self.take(self.varint())
}

///|
fn Reader::header(
  self : Reader,
  first : Int32,
) -> (Bytes?, Bytes) raise WireError {
  let hint = if first == 1 { Some(self.value()) } else { None }
  let tag = if first == 1 { self.tag() } else { first }
  guard tag == 2 else { raise BadTag(self.tag_at) }
  (hint, self.value())
}

///|
/// Decode one complete raw v2 record. Reject unknown or misplaced fields,
/// overflowing lengths and trailing data. This does not verify the signature.
pub fn decode_v2(data : Bytes) -> @token.Macaroon raise WireError {
  guard data.get(0) is Some(2) else { raise BadTag(0) }
  let r : Reader = { data, pos: 1, tag_at: 0, }
  let (location, identifier) = r.header(r.tag())
  guard r.tag() == 0 else { raise BadTag(r.tag_at) }
  let cs : Array[@token.Caveat] = []
  let mut tag = r.tag()
  while tag != 0 {
    let (hint, cid) = r.header(tag)
    let next = r.tag()
    let vid = if next == 4 {
      let v = r.value()
      guard r.tag() == 0 else { raise BadTag(r.tag_at) }
      Some(v)
    } else {
      guard next == 0 else { raise BadTag(r.tag_at) }
      None
    }
    cs.push({ location: hint, identifier: cid, vid, })
    tag = r.tag()
  }
  guard r.tag() == 6 else { raise BadTag(r.tag_at) }
  let sig = signature(r.value())
  guard !r.more() else { raise BadTag(r.pos) }
  {
    location,
    identifier,
    caveats: ReadOnlyArray::from_array(cs),
    signature: sig,
  }
}
