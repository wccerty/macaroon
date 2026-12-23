///|
/// A trusted service name, uppercase method and canonical application route.
/// Use the route selected by the server, never a path supplied by the token.
#derive(Eq)
pub(all) struct Target {
  audience : Bytes
  verb : Bytes
  path : Bytes
}

///|
/// InvalidTarget and InvalidTime describe caller input. IncompleteScope
/// means an authenticated root lacks a required first-party condition.
/// Rejected wraps the original verifier failure, including discharge errors.
#derive(Eq)
pub suberror PolicyError {
  InvalidTarget
  InvalidTime
  IncompleteScope
  Rejected(@verifier.Denied)
}

///|
fn unreserved(b : Byte) -> Bool {
  match b {
    b'A'..<=b'Z' | b'a'..<=b'z' | b'0'..<=b'9' | b'-' | b'.' | b'_' | b'~' =>
      true
    _ => false
  }
}

///|
// Keep the profile independent of HTTP frameworks and their normalization.
fn valid_path(path : Bytes) -> Bool {
  if path == b"/" {
    return true
  }
  guard path.has_prefix(b"/") else { return false }
  let mut start = 1
  for i in 1..<=path.length() {
    if i == path.length() || path[i] == b'/' {
      let segment = path[start:i]
      if segment.is_empty() || segment == b"." || segment == b".." {
        return false
      }
      start = i + 1
    } else if !unreserved(path[i]) {
      return false
    }
  }
  true
}

///|
fn Target::facts(self : Target) -> Array[Bytes] raise PolicyError {
  guard !self.audience.is_empty() &&
    !self.verb.is_empty() &&
    valid_path(self.path) else {
    raise InvalidTarget
  }
  for b in self.audience {
    guard unreserved(b) else { raise InvalidTarget }
  }
  for b in self.verb {
    guard b >= b'A' && b <= b'Z' else { raise InvalidTarget }
  }
  [
    b"audience = " + self.audience,
    b"method = " + self.verb,
    b"path = " + self.path,
  ]
}

///|
/// Append exact target conditions and a half-open Unix time window in seconds.
/// Each additional restriction must also be satisfied. Never send the original
/// unrestricted token to the recipient.
pub fn restrict(
  m : @token.Macaroon,
  target~ : Target,
  expires_at~ : Int64,
  not_before? : Int64,
) -> @token.Macaroon raise PolicyError {
  let conditions = target.facts()
  guard expires_at > 0 else { raise InvalidTime }
  if not_before is Some(start) {
    guard start >= 0 && start < expires_at else { raise InvalidTime }
    conditions.push(b"time >= " + @utf8.encode(start.to_string()))
  }
  conditions.push(b"time < " + @utf8.encode(expires_at.to_string()))
  m.restrict_all(conditions)
}

///|
// Parse canonical non-negative decimal seconds without rounding or wrapping.
fn seconds(digits : BytesView) -> Int64? {
  guard !digits.is_empty() && digits.length() <= 19 else { return None }
  if digits.length() > 1 && digits[0] == b'0' {
    return None
  }
  let mut n : Int64 = 0
  for b in digits {
    guard b >= b'0' && b <= b'9' else { return None }
    let digit = (b.to_int() - 48).to_int64()
    guard n < 922337203685477580L || (n == 922337203685477580L && digit <= 7) else {
      return None
    }
    n = n * 10 + digit
  }
  Some(n)
}

///|
fn valid_time(c : Bytes, now : Int64) -> Bool {
  if c.strip_prefix(b"time < ") is Some(s) {
    seconds(s) is Some(end) && now < end
  } else if c.strip_prefix(b"time >= ") is Some(s) {
    seconds(s) is Some(start) && now >= start
  } else {
    false
  }
}

///|
/// Require an authenticated root with audience, method, path and expiration.
/// Discharges use the same predicates but cannot supply missing root bounds.
/// The caller provides a trusted resource identifier and Unix seconds.
/// All unknown conditions are rejected. Only authorize on successful return.
///
/// ```moonbit check
/// test {
///   let target : @policy.Target = {
///     audience: b"reports",
///     verb: b"GET",
///     path: b"/reports/7",
///   }
///   let key = b"demo"
///   let root = @token.issue(key~, identifier=b"report-7")
///   let link = @policy.restrict(root, target~, expires_at=120L)
///   @policy.authorize(
///     link,
///     key~,
///     expected_identifier=b"report-7",
///     target~,
///     now=100L,
///   )
/// }
/// ```
pub fn authorize(
  root : @token.Macaroon,
  key~ : Bytes,
  expected_identifier~ : Bytes,
  target~ : Target,
  now~ : Int64,
  discharges~ : Array[@token.Macaroon] = [],
  check_locations~ : (@token.Macaroon) -> Bool = _ => true,
) -> Unit raise PolicyError {
  guard now >= 0 else { raise InvalidTime }
  let facts = target.facts()
  @verifier.verify(
    root,
    key~,
    expected_identifier~,
    check_locations~,
    exact=facts,
    general=c => valid_time(c, now),
    discharges~,
  ) catch {
    e => raise Rejected(e)
  }
  // Verification establishes the value of every condition. Check presence
  // independently so duplicates or a third-party CID cannot fill a gap.
  let mut audience = false
  let mut verb = false
  let mut path = false
  let mut expiry = false
  for c in root.caveats {
    if c.vid is None {
      let id = c.identifier
      if id == facts[0] {
        audience = true
      } else if id == facts[1] {
        verb = true
      } else if id == facts[2] {
        path = true
      } else if id.has_prefix(b"time < ") {
        expiry = true
      }
    }
  }
  guard audience && verb && path && expiry else { raise IncompleteScope }
}
