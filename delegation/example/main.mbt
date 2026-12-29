///|
// Fixed data for a warehouse export. The service computes the row counts.
fn run() -> Unit raise {
  let key = b"example signing secret"
  let grant : @delegation.Scope = {
    audience: "warehouse",
    tenant: "north",
    methods: ["GET", "POST"],
    resource: Subtree("/reports"),
    not_before: 100L,
    expires_at: 400L,
    max_units: 1000L,
  }
  let original = @delegation.issue(key~, identifier=b"export-42", scope=grant)
  // This step uses only the original token. No signing key is passed.
  let recipient = @delegation.attenuate(original, scope={
    ..grant,
    resource: Subtree("/reports/sales"),
    methods: ["GET"],
    expires_at: 180L,
    max_units: 100L,
  })
  let wire = @codec.encode(recipient, V2)
  let day : @delegation.Operation = {
    verb: "GET",
    path: "/reports/sales/daily",
    units: 40L,
  }
  let week = { ..day, path: "/reports/sales/weekly", units: 60L, }
  let batch : @delegation.Request = {
    audience: "warehouse",
    tenant: "north",
    now: 120L,
    operations: [day, week],
  }
  fn allowed(request : @delegation.Request) -> Bool {
    try {
      @delegation.authorize_wire(
        wire,
        key~,
        expected_identifier=b"export-42",
        request~,
      )
      true
    } catch {
      _ => false
    }
  }
  guard allowed(batch) else { fail("valid export denied") }
  println("100 rows allowed")
  guard !allowed({ ..batch, operations: [day, { ..week, units: 61L, }], }) else {
    fail("excess rows")
  }
  println("101 rows denied")
  guard !allowed({
    ..batch,
    operations: [day, { ..week, path: "/reports/sales-archive", }],
  }) else {
    fail("sibling folder")
  }
  println("mixed folders denied")
  guard !allowed({ ..batch, tenant: "south", }) else { fail("wrong tenant") }
  println("other tenant denied")
  guard !allowed({ ..batch, now: 180L, }) else { fail("expired grant") }
  println("expired grant denied")
}

///|
fn main {
  run() catch {
    _ => abort("delegated export failed")
  }
}
