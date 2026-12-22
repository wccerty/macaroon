///|
fn authorize() -> Unit raise {
  // In production the issuer shares a fresh, private caveat key with the MFA service.
  let key = b"demo vault key"
  let shared = b"demo MFA key"
  let cid = b"challenge-19"
  let root = @token.issue(location=b"vault", key~, identifier=b"vault-7").third_party(
    location=b"mfa",
    key=shared,
    identifier=cid,
  )
  // Only after successful MFA, the service issues a proof scoped to this session.
  let proof = @token.issue(location=b"mfa", key=shared, identifier=cid).restrict(
    b"session = 42",
  )
  // Pin unsigned routing hints to local configuration, including the discharge.
  fn check_locations(m : @token.Macaroon) -> Bool {
    if m.identifier == b"vault-7" {
      m.location == Some(b"vault") &&
      m.caveats.length() == 1 &&
      m.caveats[0].identifier == cid &&
      m.caveats[0].location == Some(b"mfa") &&
      m.caveats[0].vid is Some(_)
    } else {
      m.identifier == cid &&
      m.location == Some(b"mfa") &&
      m.caveats.all(c => c.location is None)
    }
  }
  // The current session comes from the vault, independently of the proof.
  fn check(d : @token.Macaroon, session : Bytes) -> @verifier.Denied? {
    try {
      @verifier.verify(
        root,
        key~,
        expected_identifier=b"vault-7",
        check_locations~,
        exact=[b"session = " + session],
        discharges=[d],
      )
      None
    } catch {
      e => Some(e)
    }
  }
  guard check(proof, b"42") is Some(BadBinding) else {
    fail("expected binding error")
  }
  println("unbound denied")
  let other = @token.issue(location=b"vault", key~, identifier=b"vault-8")
  guard check(other.prepare_for_request(proof), b"42") is Some(BadBinding) else {
    fail("expected wrong-root rejection")
  }
  println("wrong root denied")
  let prepared = root.prepare_for_request(proof)
  guard check(prepared, b"43") is Some(Unsatisfied(0)) else {
    fail("expected session mismatch")
  }
  println("other session denied")
  guard check(prepared, b"42") is None else { fail("expected access") }
  println("bound allowed")
}

///|
fn main {
  authorize() catch {
    _ => abort("MFA demo failed")
  }
}
