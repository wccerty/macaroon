///|
fn authorize() -> Unit raise {
  // In production the issuer shares a fresh, private caveat key with the MFA service.
  let key = b"demo vault key"
  let shared = b"demo MFA key"
  let cid = b"challenge-19"
  let root = @token.issue(key~, identifier=b"vault-7").third_party(
    location=b"mfa",
    key=shared,
    identifier=cid,
  )
  // Only after successful MFA, the service issues a proof scoped to this session.
  let proof = @token.issue(key=shared, identifier=cid).restrict(b"session = 42")
  let exact = [b"session = 42"]
  let denied = try {
    @verifier.verify(root, key~, exact~, discharges=[proof])
    false
  } catch {
    BadBinding => true
    e => raise e
  }
  guard denied else { fail("unbound discharge accepted") }
  println("unbound denied")
  let prepared = root.prepare_for_request(proof)
  @verifier.verify(root, key~, exact~, discharges=[prepared])
  println("bound allowed")
}

///|
fn main {
  authorize() catch {
    _ => abort("MFA demo failed")
  }
}
