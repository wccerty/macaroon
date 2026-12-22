///|
fn packet(
  out : @buffer.Buffer,
  label : Bytes,
  data : Bytes,
) -> Unit raise WireError {
  guard data.length() <= 65535 - 6 - label.length() else {
    raise BadLength(out.length())
  }
  let size = data.length() + 6 + label.length()
  out.write_string_utf8(size.to_string(radix=16).pad_start(4, '0'))
  out.write_bytesview(label)
  out.write_byte(32)
  out.write_bytesview(data)
  out.write_byte(10)
}

///|
/// Encode packets as unpadded Base64url. Each packet including its framing
/// must fit in 65535 bytes. BadLength gives the failing packet's offset.
/// Use libmacaroons=true for C readers that require a leading location packet.
/// This maps a missing root or discharge location to an explicit empty hint.
pub fn encode_v1(
  m : @token.Macaroon,
  libmacaroons~ : Bool = false,
) -> String raise WireError {
  let out = @buffer.Buffer()
  if m.location is Some(l) {
    packet(out, b"location", l)
  } else if libmacaroons {
    packet(out, b"location", b"")
  }
  packet(out, b"identifier", m.identifier)
  for c in m.caveats {
    packet(out, b"cid", c.identifier)
    if c.vid is Some(v) {
      packet(out, b"vid", v)
    }
    if c.location is Some(l) {
      packet(out, b"cl", l)
    }
  }
  packet(out, b"signature", signature(m.signature))
  b64(out.to_bytes())
}

///|
fn Reader::packet(self : Reader) -> (Bytes, Bytes) raise WireError {
  let at = self.pos
  self.tag_at = at
  let prefix = unhex(text(self.take(4)))
  let n = prefix[0].to_int() * 256 + prefix[1].to_int()
  guard n >= 7 else { raise BadLength(at) }
  let body = self.take(n - 4)
  guard body[n - 5] == 10 && body.find(b" ") is Some(split) else {
    raise BadTag(at)
  }
  (body[:split].to_owned(), body[split + 1:n - 5].to_owned())
}

///|
/// Decode one v1 envelope. Accept standard or URL-safe Base64 with optional
/// padding. No whitespace, duplicate packets within a slot, or trailing bytes.
/// The returned token still requires verification.
pub fn decode_v1(s : String) -> @token.Macaroon raise WireError {
  let r : Reader = { data: unbase(s), pos: 0, tag_at: 0, }
  let mut pair = r.packet()
  let location = if pair.0 == b"location" {
    let l = pair.1
    pair = r.packet()
    Some(l)
  } else {
    None
  }
  guard pair.0 == b"identifier" else { raise BadTag(r.tag_at) }
  let identifier = pair.1
  let cs : Array[@token.Caveat] = []
  pair = r.packet()
  while pair.0 == b"cid" {
    let cid = pair.1
    pair = r.packet()
    // A CID owns both optional packets, in either order. Even an empty
    // packet occupies its slot, so a duplicate cannot overwrite it.
    let mut vid = None
    let mut hint = None
    while pair.0 == b"vid" || pair.0 == b"cl" {
      if pair.0 == b"vid" {
        guard vid is None else { raise BadTag(r.tag_at) }
        vid = Some(pair.1)
      } else {
        guard hint is None else { raise BadTag(r.tag_at) }
        hint = Some(pair.1)
      }
      pair = r.packet()
    }
    cs.push({ identifier: cid, vid, location: hint, })
  }
  guard pair.0 == b"signature" else { raise BadTag(r.tag_at) }
  guard !r.more() else { raise BadTag(r.pos) }
  {
    location,
    identifier,
    caveats: ReadOnlyArray::from_array(cs),
    signature: signature(pair.1),
  }
}
