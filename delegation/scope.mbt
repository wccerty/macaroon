///|
/// A subtree includes its own path and descendants at segment boundaries.
#derive(Eq)
pub(all) enum Resource {
  Exact(String)
  Subtree(String)
}

///|
/// One complete grant. Methods are ASCII uppercase, sorted and unique.
/// The clock uses Unix seconds. max_units applies to the entire request.
#derive(Eq)
pub(all) struct Scope {
  audience : String
  tenant : String
  methods : ReadOnlyArray[String]
  resource : Resource
  not_before : Int64
  expires_at : Int64
  max_units : Int64
}

///|
/// The server derives the canonical route, verb and positive cost.
pub(all) struct Operation {
  verb : String
  path : String
  units : Int64
}

///|
/// Supply trusted facts for one request containing 1 to 128 operations.
/// All operations must be allowed. No partial success is returned.
pub(all) struct Request {
  audience : String
  tenant : String
  now : Int64
  operations : ReadOnlyArray[Operation]
}

///|
/// Condition indexes are zero based. Denied retains the verifier error.
/// Only expose a generic rejection to untrusted clients.
#derive(Eq)
pub suberror GrantError {
  InvalidIdentity
  InvalidScope
  InvalidRequest
  MissingScope
  InvalidCondition(Int32)
  Disjoint
  WouldWiden
  Denied(@verifier.Denied)
  Decode(@codec.RequestError)
}

///|
fn plain(c : Char) -> Bool {
  match c {
    'A'..<='Z' | 'a'..<='z' | '0'..<='9' | '-' | '_' | '.' | '~' => true
    _ => false
  }
}

///|
fn valid_name(value : String) -> Bool {
  !value.is_empty() && value.length() <= 64 && value.all(plain)
}

///|
fn valid_method(verb : String) -> Bool {
  !verb.is_empty() && verb.length() <= 16 && verb.all(c => c >= 'A' && c <= 'Z')
}

///|
// The wire profile uses ASCII lexicographic order even for unequal lengths.
fn precedes(left : String, right : String) -> Bool {
  for i in 0..<left.length() {
    if i == right.length() {
      return false
    }
    if left[i] != right[i] {
      return left[i] < right[i]
    }
  }
  left.length() < right.length()
}

///|
fn valid_route(path : String) -> Bool {
  if path == "/" {
    return true
  }
  guard path.length() <= 512 && path.has_prefix("/") else { return false }
  for segment in path[1:].split("/") {
    guard !segment.is_empty() &&
      segment != "." &&
      segment != ".." &&
      segment.all(plain) else {
      return false
    }
  }
  true
}

///|
fn Resource::path(self : Resource) -> String {
  match self {
    Exact(p) | Subtree(p) => p
  }
}

///|
fn Resource::matches(self : Resource, route : String) -> Bool {
  match self {
    Exact(p) => p == route
    Subtree(p) =>
      p == "/" ||
      p == route ||
      (
        route.length() > p.length() &&
        route[p.length()] == '/' &&
        route.has_prefix(p)
      )
  }
}

///|
fn Resource::intersection(self : Resource, other : Resource) -> Resource? {
  match (self, other) {
    (Exact(p), _) => if other.matches(p) { Some(self) } else { None }
    (_, Exact(p)) => if self.matches(p) { Some(other) } else { None }
    (Subtree(a), Subtree(b)) =>
      if self.matches(b) {
        Some(other)
      } else if other.matches(a) {
        Some(self)
      } else {
        None
      }
  }
}

///|
/// Check the scope fields before signing or intersecting. This checks
/// syntax and window ordering only, without checking the current time.
pub fn Scope::valid(self : Scope) -> Bool {
  guard valid_name(self.audience) &&
    valid_name(self.tenant) &&
    self.methods.length() > 0 &&
    self.methods.length() <= 16 &&
    self.not_before >= 0 &&
    self.not_before < self.expires_at &&
    self.max_units > 0 &&
    valid_route(self.resource.path()) else {
    return false
  }
  for i, verb in self.methods {
    guard valid_method(verb) && (i == 0 || precedes(self.methods[i - 1], verb)) else {
      return false
    }
  }
  true
}

///|
/// Compute the shared rights of two grants. Disjoint means no operation
/// could satisfy both. This is a planning operation, not authentication.
pub fn Scope::intersect(self : Scope, other : Scope) -> Scope raise GrantError {
  guard self.valid() && other.valid() else { raise InvalidScope }
  guard self.audience == other.audience && self.tenant == other.tenant else {
    raise Disjoint
  }
  let start = if self.not_before > other.not_before {
    self.not_before
  } else {
    other.not_before
  }
  let end = if self.expires_at < other.expires_at {
    self.expires_at
  } else {
    other.expires_at
  }
  guard start < end &&
    self.resource.intersection(other.resource) is Some(resource) else {
    raise Disjoint
  }
  let methods : Array[String] = []
  for m in self.methods {
    if other.methods.contains(m) {
      methods.push(m)
    }
  }
  guard !methods.is_empty() else { raise Disjoint }
  {
    ..self,
    resource,
    methods: ReadOnlyArray::from_array(methods),
    not_before: start,
    expires_at: end,
    max_units: if self.max_units < other.max_units {
      self.max_units
    } else {
      other.max_units
    },
  }
}

///|
/// Check the shape and individual costs of a batch. A well-formed request
/// still requires authorization against the signed scopes and any quota.
pub fn Request::valid(self : Request) -> Bool {
  guard valid_name(self.tenant) &&
    valid_name(self.audience) &&
    self.now >= 0 &&
    self.operations.length() > 0 &&
    self.operations.length() <= 128 else {
    return false
  }
  for op in self.operations {
    guard op.units > 0 && valid_method(op.verb) && valid_route(op.path) else {
      return false
    }
  }
  true
}

///|
fn Scope::permits(self : Scope, request : Request) -> Bool {
  guard self.audience == request.audience &&
    self.tenant == request.tenant &&
    self.not_before <= request.now &&
    request.now < self.expires_at else {
    return false
  }
  // Never add the costs: a batch total may exceed Int64 even for valid items.
  let mut remaining = self.max_units
  for op in request.operations {
    guard op.units <= remaining &&
      self.methods.contains(op.verb) &&
      self.resource.matches(op.path) else {
      return false
    }
    remaining -= op.units
  }
  true
}
