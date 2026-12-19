///|
/// The verifier builds facts from the actual request.
fn allowed(m : @token.Macaroon, verb : Bytes) -> Bool {
  try {
    @verifier.verify(m, key=b"demo only", expected_identifier=b"report-7", exact=[
      b"path = /reports/7",
      b"method = " + verb,
    ])
    true
  } catch {
    _ => false
  }
}

///|
fn main {
  let root = @token.issue(
    location=b"reports",
    key=b"demo only",
    identifier=b"report-7",
  )
  let link = root.restrict(b"path = /reports/7").restrict(b"method = GET")
  println(if allowed(link, b"GET") { "GET allowed" } else { "GET denied" })
  println(
    if allowed(link, b"DELETE") {
      "DELETE allowed"
    } else {
      "DELETE denied"
    },
  )
}
