///|
/// Native wire forms. V1 includes its Base64 envelope. V2 is raw binary.
pub(all) enum Format {
  V1
  V2
  V2Json
}

///|
/// Return a complete wire message, with text encoded as UTF-8.
pub fn encode(m : @token.Macaroon, format : Format) -> Bytes raise WireError {
  match format {
    V1 => @utf8.encode(encode_v1(m))
    V2 => encode_v2(m)
    V2Json => @utf8.encode(encode_json(m))
  }
}

///|
/// Recognize the wire form once. An invalid payload never falls back to another
/// parser. The optional byte budget is applied before any decoding or parsing.
/// Without max_bytes the record size is unrestricted. Verify before use.
///
/// ```moonbit check
/// test {
///   let m = @token.issue(key=b"demo", identifier=b"report-7")
///   let wire = @codec.encode(m, V2)
///   assert_true(@codec.decode(wire, max_bytes=4096) == m)
/// }
/// ```
pub fn decode(
  data : Bytes,
  max_bytes? : Int32,
  pymacaroons~ : Bool = false,
) -> @token.Macaroon raise WireError {
  if max_bytes is Some(limit) && data.length() > limit {
    raise InputTooLarge(data.length(), limit)
  }
  guard data.get(0) is Some(first) else { raise Truncated(0) }
  if first == 2 {
    return decode_v2(data)
  }
  let s = text(data)
  if s.trim_start(chars=" \n\t\r").has_prefix("{") {
    parse_json(s, pymacaroons~)
  } else {
    decode_v1(s)
  }
}
