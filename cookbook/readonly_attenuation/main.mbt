///|
/// Build facts from the requested report and HTTP method, never from the link.
fn allowed(link : @token.Macaroon, report : Bytes, verb : Bytes) -> Bool {
  try {
    @verifier.verify(
      link,
      key=b"demo only",
      expected_identifier=b"report-" + report,
      exact=[b"path = /reports/" + report, b"method = " + verb],
    )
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
  guard allowed(link, b"7", b"GET") else { abort("read failed") }
  println("GET allowed")
  guard !allowed(link, b"7", b"DELETE") else { abort("write allowed") }
  println("DELETE denied")
  guard !allowed(link, b"8", b"GET") else { abort("wrong report allowed") }
  println("other report denied")
}
