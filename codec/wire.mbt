///|
/// Wire syntax and size failures. InputTooLarge carries (actual, limit).
/// Offsets are zero-based in the decoded v1 packet stream or raw v2 bytes.
/// BadField and Conflict identify a JSON member and its logical name respectively.
#derive(Eq)
pub suberror WireError {
  InputTooLarge(Int32, Int32)
  Truncated(Int32)
  BadLength(Int32)
  BadTag(Int32)
  BadSignatureLength
  BadBase64
  BadHex
  BadText
  BadJson
  BadField(String)
  Conflict(String)
}

///|
priv struct Reader {
  data : Bytes
  mut pos : Int32
  mut tag_at : Int32
}

///|
fn Reader::take(self : Reader, n : Int32) -> Bytes raise WireError {
  let start = self.pos
  guard n >= 0 && n <= self.data.length() - start else {
    raise Truncated(start)
  }
  self.pos += n
  self.data[start:self.pos].to_owned()
}

///|
fn Reader::more(self : Reader) -> Bool {
  self.pos < self.data.length()
}

///|
fn text(data : Bytes) -> String raise WireError {
  @utf8.decode(data, ignore_bom=false) catch {
    _ => raise BadText
  }
}

///|
fn b64(data : Bytes) -> String {
  @base64.encode(data, url_safe=true, padding=false)
}

///|
fn unbase(s : String) -> Bytes raise WireError {
  let url = s.contains_any(chars="-_")
  guard !(url && s.contains_any(chars="+/")) else { raise BadBase64 }
  let data = @base64.decode(s, url_safe=url, ignore_whitespace=false) catch {
    _ => raise BadBase64
  }
  // A canonical re-encoding detects stray padding and non-zero unused bits.
  guard @base64.encode(data, url_safe=url, padding=s.contains("=")) == s else {
    raise BadBase64
  }
  data
}

///|
fn unhex(s : String) -> Bytes raise WireError {
  @hex.decode(s) catch {
    _ => raise BadHex
  }
}

///|
fn signature(data : Bytes) -> Bytes raise WireError {
  guard data.length() == 32 else { raise BadSignatureLength }
  data
}
