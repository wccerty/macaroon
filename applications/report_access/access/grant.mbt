///|
/// Application input and verification failures. Never return raw credential data.
#derive(Eq)
pub(all) suberror AccessError {
  BadInput
  Denied
}

///|
/// Require a 32-byte key provisioned as 64 hex characters.
pub fn read_key(text : String) -> Bytes raise AccessError {
  guard text.length() == 64 else { raise BadInput }
  @hex.decode(text) catch {
    _ => raise BadInput
  }
}

///|
/// Read a positive, canonical decimal count bounded by the supplied maximum.
pub fn count(text : String, maximum : Int32) -> Int32 raise AccessError {
  guard !text.is_empty() && !text.has_prefix("0") && maximum > 0 else {
    raise BadInput
  }
  let mut n = 0
  for c in text {
    guard c >= '0' && c <= '9' else { raise BadInput }
    let d = c.to_int() - 48
    guard n < maximum / 10 || (n == maximum / 10 && d <= maximum % 10) else {
      raise BadInput
    }
    n = n * 10 + d
  }
  n
}

///|
/// A trusted resource ID and the precise request scope expected by the verifier.
pub struct Scope {
  id : Bytes
  target : @policy.Target
}

///|
pub fn scope(
  id : String,
  audience : String,
  verb : String,
  path : String,
) -> Scope raise AccessError {
  guard !id.is_empty() &&
    id.length() <= 128 &&
    audience.length() <= 128 &&
    verb.length() <= 16 &&
    path.length() <= 512 else {
    raise BadInput
  }
  {
    id: @utf8.encode(id),
    target: {
      audience: @utf8.encode(audience),
      verb: @utf8.encode(verb),
      path: @utf8.encode(path),
    },
  }
}

///|
fn expiration(now : Int64, ttl : Int32) -> Int64 raise AccessError {
  guard ttl > 0 &&
    ttl <= 3600 &&
    now >= 0 &&
    now <= 9223372036854775807L - ttl.to_int64() else {
    raise BadInput
  }
  now + ttl.to_int64()
}

///|
/// Issue a bounded v2 Base64url token, valid from now up to but excluding expiry.
pub fn issue(
  scope : Scope,
  key : Bytes,
  now : Int64,
  ttl : Int32,
) -> String raise AccessError {
  guard key.length() == 32 else { raise BadInput }
  let expires_at = expiration(now, ttl)
  let root = @token.issue(key~, identifier=scope.id)
  let grant = @policy.restrict(
    root,
    target=scope.target,
    not_before=now,
    expires_at~,
  ) catch {
    _ => raise BadInput
  }
  encode(grant)
}

///|
fn encode(m : @token.Macaroon) -> String raise AccessError {
  let wire = @codec.encode_v2_base64(m) catch { _ => raise BadInput }
  guard wire.length() <= 4096 else { raise BadInput }
  wire
}

///|
fn decode(wire : String) -> @token.Macaroon raise AccessError {
  @codec.decode_v2_base64(wire, max_chars=4096) catch {
    _ => raise Denied
  }
}

///|
/// Append a deadline without a key. Earlier deadlines remain in force.
/// This does not authenticate the input token.
pub fn shorten(
  wire : String,
  now : Int64,
  ttl : Int32,
) -> String raise AccessError {
  let end = expiration(now, ttl)
  encode(decode(wire).restrict(b"time < " + @utf8.encode(end.to_string())))
}

///|
fn authorize(
  scope : Scope,
  grant : @token.Macaroon,
  key : Bytes,
  now : Int64,
) -> Unit raise AccessError {
  guard key.length() == 32 && now >= 0 else { raise BadInput }
  @policy.authorize(
    grant,
    key~,
    expected_identifier=scope.id,
    target=scope.target,
    now~,
  ) catch {
    InvalidTarget | InvalidTime => raise BadInput
    _ => raise Denied
  }
}

///|
/// Verify against caller-supplied trusted facts. This offline check does not
/// consult revocation state or remaining uses maintained by a service.
pub fn verify(
  scope : Scope,
  wire : String,
  key : Bytes,
  now : Int64,
) -> Unit raise AccessError {
  authorize(scope, decode(wire), key, now)
}
