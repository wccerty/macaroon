///|
test "append 128 sequential" (it : @bench.T) {
  let root = @token.issue(key=b"demo", identifier=b"id")
  let conditions = Array::make(128, b"method = GET")
  it.bench(fn() {
    let mut m = root
    for c in conditions {
      m = m.restrict(c)
    }
    it.keep(m)
  })
}

///|
test "append 128 batch" (it : @bench.T) {
  let root = @token.issue(key=b"demo", identifier=b"id")
  let conditions = Array::make(128, b"method = GET")
  it.bench(fn() { it.keep(root.restrict_all(conditions)) })
}

///|
test "issue with four constraints" (it : @bench.T) {
  let target : @policy.Target = {
    audience: b"reports",
    verb: b"GET",
    path: b"/reports/7",
  }
  it.bench(fn() {
    let root = @token.issue(key=b"demo", identifier=b"id")
    it.keep(try! @policy.restrict(root, target~, expires_at=200L))
  })
}

///|
test "authorize with four constraints" (it : @bench.T) {
  let target : @policy.Target = {
    audience: b"reports",
    verb: b"GET",
    path: b"/reports/7",
  }
  let root = @token.issue(key=b"demo", identifier=b"id")
  let link = @policy.restrict(root, target~, expires_at=200L)
  it.bench(fn() {
    try! @policy.authorize(
      link,
      key=b"demo",
      expected_identifier=b"id",
      target~,
      now=100L,
    )
  })
}

///|
test "decode v2 binary and base64" (it : @bench.T) {
  let root = @token.issue(key=b"demo", identifier=b"id")
  let link = root.restrict_all([
    b"audience = reports", b"method = GET", b"path = /reports/7", b"time < 200",
  ])
  let raw = @codec.encode_v2(link)
  let text = @codec.encode_v2_base64(link)
  it.bench(name="binary", fn() { it.keep(try! @codec.decode_v2(raw)) })
  it.bench(name="base64", fn() { it.keep(try! @codec.decode_v2_base64(text)) })
}

///|
test "decode and verify a root with one bound discharge" (it : @bench.T) {
  let root = @token.issue(key=b"demo", identifier=b"id").third_party(
    key=b"proof",
    identifier=b"auth",
    nonce=Bytes::make(24, 4),
  )
  let d = root.prepare_for_request(
    @token.issue(key=b"proof", identifier=b"auth").restrict(b"fresh"),
  )
  let wire = @codec.encode_v2(root)
  let ds = [@codec.encode_v2(d)]
  it.bench(fn() {
    let (grant, discharges) = try! @codec.decode_request(
      wire,
      discharges=ds,
      max_total_bytes=4096,
      max_discharges=1,
    )
    try! @verifier.verify(
      grant,
      key=b"demo",
      expected_identifier=b"id",
      exact=[b"fresh"],
      discharges~,
    )
  })
}
