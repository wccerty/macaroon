// Test-only bridge for check.py. Never pass real credentials on the command line.

///|
fn read(kind : String, wire : String) -> @token.Macaroon raise {
  match kind {
    "v1" => @codec.decode_v1(wire)
    "v2" => @codec.decode_v2_base64(wire)
    "json" => @codec.decode_json(wire, pymacaroons=true)
    _ => fail("bad wire format")
  }
}

///|
fn exchange() -> Unit raise {
  guard @env.args() is [.., kind, grant, bound, plain] else {
    fail("run python interop/check.py")
  }
  let root = read(kind, grant)
  let target : @policy.Target = {
    audience: b"reports",
    verb: b"GET",
    path: b"/reports/7",
  }
  let key = b"root-demo"
  let proof = read(kind, bound)
  let unbound = read(kind, plain)
  fn check(d : @token.Macaroon, now : Int64) -> @policy.PolicyError? {
    try {
      @policy.authorize(
        root,
        key~,
        target~,
        expected_identifier=b"report-7",
        now~,
        discharges=[d],
      )
      None
    } catch {
      e => Some(e)
    }
  }
  guard check(proof, 149L) is None else { fail("bound rejected") }
  guard check(unbound, 149L) is Some(Rejected(BadBinding)) else {
    fail("unbound")
  }
  guard check(proof, 150L) is Some(Rejected(Unsatisfied(0))) else {
    fail("expiration")
  }
  // Issue a new challenge with an independent nonce for the reverse direction.
  let fresh = @policy.restrict(
    @token.issue(key~, identifier=b"report-7", location=b"reports"),
    target~,
    not_before=100L,
    expires_at=200L,
  ).third_party(key=b"shared-demo", identifier=b"challenge", location=b"auth")
  let d = @token.issue(
    key=b"shared-demo",
    identifier=b"challenge",
    location=b"auth",
  ).restrict(b"time < 150")
  guard check(fresh.prepare_for_request(d), 149L) is Some(Rejected(BadBinding)) else {
    fail("proof from another root")
  }
  for m in [fresh, fresh.prepare_for_request(d), d] {
    println(
      match kind {
        "v1" => @codec.encode_v1(m, libmacaroons=true)
        "v2" => @codec.encode_v2_base64(m)
        _ => @codec.encode_json(m)
      },
    )
  }
}

///|
fn main {
  exchange() catch {
    e => abort(e.to_string())
  }
}
