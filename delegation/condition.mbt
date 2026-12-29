///|
// One self-contained first-party condition per delegation. No field can
// fall back to a default when a holder drops or misspells it.
fn Scope::condition(self : Scope) -> Bytes {
  let kind = match self.resource {
    Exact(_) => "exact"
    Subtree(_) => "tree"
  }
  let parts = [
    "grant-v1",
    self.audience,
    self.tenant,
    self.methods.iter().join(","),
    kind,
    self.resource.path(),
    self.not_before.to_string(),
    self.expires_at.to_string(),
    self.max_units.to_string(),
  ]
  @utf8.encode(parts.iter().join(" "))
}

///|
fn decimal(field : StringView) -> Int64? {
  guard !field.is_empty() &&
    field.length() <= 19 &&
    (field.length() == 1 || !field.has_prefix("0")) &&
    field.all(c => c >= '0' && c <= '9') else {
    return None
  }
  Some(@string.parse_int64(field, radix=10)) catch {
    _ => None
  }
}

///|
fn parse_condition(bytes : Bytes) -> Scope? {
  guard bytes.length() <= 1024 else { return None }
  let text = @utf8.decode(bytes, ignore_bom=false) catch { _ => return None }
  guard text.split(" ").to_array()
    is ["grant-v1", audience, tenant, methods, kind, path, start, end, units] else {
    return None
  }
  guard decimal(start) is Some(not_before) &&
    decimal(end) is Some(expires_at) &&
    decimal(units) is Some(max_units) else {
    return None
  }
  let resource : Resource = match kind {
    "exact" => Exact(path.to_owned())
    "tree" => Subtree(path.to_owned())
    _ => return None
  }
  let names : Array[String] = []
  for verb in methods.split(",") {
    guard names.length() < 16 else { return None }
    names.push(verb.to_owned())
  }
  let scope : Scope = {
    audience: audience.to_owned(),
    tenant: tenant.to_owned(),
    methods: ReadOnlyArray::from_array(names),
    resource,
    not_before,
    expires_at,
    max_units,
  }
  if scope.valid() {
    Some(scope)
  } else {
    None
  }
}

///|
/// Preview the intersection of all first-party conditions on a root.
/// This does not authenticate the token, evaluate discharges or authorize
/// access. Use only for display or planning a further delegation.
pub fn inspect_unverified(root : @token.Macaroon) -> Scope raise GrantError {
  let mut effective : Scope? = None
  for i, caveat in root.caveats {
    if caveat.vid is Some(_) {
      continue
    }
    guard parse_condition(caveat.identifier) is Some(next) else {
      raise InvalidCondition(i)
    }
    effective = match effective {
      None => Some(next)
      Some(previous) => Some(previous.intersect(next))
    }
  }
  guard effective is Some(scope) else { raise MissingScope }
  scope
}
