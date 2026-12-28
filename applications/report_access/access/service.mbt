///|
/// The HTTP adapter authenticates the owner, generates IDs and supplies time.
/// None of these three facts are taken from the client's query string or body.
pub(all) struct Request {
  verb : String
  path : String
  admin : Bool
  token : String
  ttl : String
  reads : String
  fresh_id : String
  now : Int64
}

///|
#derive(ToJson)
pub struct Response {
  status : Int32
  body : Json
}

///|
priv struct Share {
  report : String
  scope : Scope
  expires : Int64
  mut left : Int32
}

///|
/// One in-memory record per outstanding share. All attenuated copies of a
/// token spend the same quota. Store calls are synchronous in the Node adapter.
struct Service {
  key : Bytes
  grants : Map[Bytes, Share]
  reports : Map[String, Summary]
}

///|
pub fn Service::new(key : Bytes, data : String) -> Service raise AccessError {
  guard key.length() == 32 else { raise BadInput }
  { key, grants: {}, reports: summarize(data), }
}

///|
fn error_response(status : Int32, reason : String) -> Response {
  { status, body: { "error": reason }, }
}

///|
fn Service::create(
  self : Service,
  req : Request,
  report : String,
) -> Response raise AccessError {
  let ttl = count(req.ttl, 3600)
  let reads = count(req.reads, 100)
  guard req.fresh_id.length() == 32 &&
    req.fresh_id.all(c => (c >= 'a' && c <= 'f') || (c >= '0' && c <= '9')) else {
    raise BadInput
  }
  let target = scope(req.fresh_id, "reports", "GET", "/reports/" + report)
  // Bounded storage, lazy expiration. A collision must never overwrite a grant.
  self.grants.retain((_, g) => g.expires > req.now && g.left > 0)
  guard self.grants.length() < 1024 && !self.grants.contains(target.id) else {
    return error_response(503, "unavailable")
  }
  let wire = issue(target, self.key, req.now, ttl)
  let expires = expiration(req.now, ttl)
  self.grants[target.id] = { report, scope: target, expires, left: reads, }
  {
    status: 201,
    body: {
      "id": req.fresh_id,
      "token": wire,
      "expires_at": expires.to_string(),
      "max_reads": reads,
    },
  }
}

///|
fn Service::read(
  self : Service,
  req : Request,
  report : String,
) -> Response raise AccessError {
  guard !req.token.is_empty() else {
    return error_response(401, "missing_token")
  }
  let grant = decode(req.token)
  // Only use the unverified ID as a lookup key. Scope and quota come from the store.
  guard self.grants.get(grant.identifier) is Some(record) &&
    record.report == report &&
    req.now < record.expires &&
    record.left > 0 else {
    raise Denied
  }
  authorize(record.scope, grant, self.key, req.now)
  guard self.reports.get(report) is Some(summary) else { raise Denied }
  // No state changes before every check passes.
  record.left -= 1
  if record.left == 0 {
    self.grants.remove(record.scope.id)
  }
  {
    status: 200,
    body: {
      "report": report,
      "invoices": summary.invoices,
      "total_cents": summary.total,
      "remaining": record.left,
    },
  }
}

///|
fn Service::manage(
  self : Service,
  req : Request,
  report : String,
  id : String,
) -> Response {
  guard req.admin else { return error_response(403, "forbidden") }
  let index = @utf8.encode(id)
  guard self.grants.get(index) is Some(record) &&
    record.report == report &&
    record.expires > req.now else {
    return error_response(404, "not_found")
  }
  if req.verb == "DELETE" {
    self.grants.remove(index)
    return { status: 200, body: { "revoked": true }, }
  }
  {
    status: 200,
    body: {
      "id": id,
      "remaining": record.left,
      "expires_at": record.expires.to_string(),
    },
  }
}

///|
/// Match the raw route exactly. Reject aliases, additional segments and queries.
pub fn Service::handle(self : Service, req : Request) -> Response {
  guard req.now >= 0 && req.path.length() <= 256 else {
    return error_response(400, "invalid_request")
  }
  let segments = req.path.split("/").to_array()
  guard segments is ["", "reports", report, ..] &&
    self.reports.get_from_string(report) is Some(_) else {
    return error_response(404, "not_found")
  }
  let number = report.to_owned()
  try {
    match segments {
      [_, _, _] if req.verb == "GET" => self.read(req, number)
      [_, _, _, "shares"] if req.verb == "POST" => {
        guard req.admin else { return error_response(403, "forbidden") }
        self.create(req, number)
      }
      [_, _, _, "shares", id] if (req.verb == "GET" || req.verb == "DELETE") &&
        id.length() == 32 => self.manage(req, number, id.to_owned())
      [_, _, _] | [_, _, _, "shares"] | [_, _, _, "shares", _] =>
        error_response(405, "method_not_allowed")
      _ => error_response(404, "not_found")
    }
  } catch {
    BadInput => error_response(400, "invalid_request")
    Denied => error_response(403, "forbidden")
  }
}
