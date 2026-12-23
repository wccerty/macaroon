///|
// Fixed test clock and demo secret. Only send the restricted token.
fn demo() -> Unit raise {
  let key = b"demo only"
  let route : @policy.Target = {
    audience: b"reports",
    verb: b"GET",
    path: b"/reports/7",
  }
  let link = @policy.restrict(
    @token.issue(key~, identifier=b"report-7"),
    target=route,
    not_before=1700000000L,
    expires_at=1700000300L,
  )
  let wire = @codec.encode_v2_base64(link)
  let received = @codec.decode_v2_base64(wire, max_chars=4096)
  // The server supplies both the target and the clock independently of the token.
  fn allowed(target : @policy.Target, now : Int64) -> Bool {
    try {
      @policy.authorize(
        received,
        key~,
        expected_identifier=b"report-7",
        target~,
        now~,
      )
      true
    } catch {
      _ => false
    }
  }
  guard !allowed(route, 1699999999L) else { fail("too early") }
  println("before start denied")
  guard allowed(route, 1700000000L) else { fail("start rejected") }
  println("at start allowed")
  guard !allowed({ ..route, audience: b"billing", }, 1700000001L) else {
    fail("wrong service")
  }
  println("other service denied")
  guard !allowed(route, 1700000300L) else { fail("expired") }
  println("at expiry denied")
}

///|
fn main {
  demo() catch {
    _ => abort("timed share failed")
  }
}
