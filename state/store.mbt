///|
/// State changes are local to one serialized owner. Never reuse a prefix
/// with the same key after a restart. The prefix is public.
struct Store {
  key : Bytes
  prefix : Bytes
  capacity : Int32
  entries : Map[Bytes, Balance]
  log : Array[Event]
  history_limit : Int32
  mut cursor : Int32
  mut clock : Int64
  mut sequence : Int64
}

///|
/// An immutable snapshot of the root's shared budget.
#derive(Eq)
pub struct Balance {
  remaining_requests : Int32
  remaining_units : Int64
  expires_at : Int64
  revoked : Bool
}

///|
/// A terminal state is retained until expiry so a caller can distinguish
/// exhausted, revoked and unknown grants. Collection drops expired entries.
#derive(Eq)
pub(all) enum Status {
  Active
  Revoked
  Expired
  Exhausted
}

///|
/// Configuration, authorization and quota failures.
#derive(Eq)
pub suberror StateError {
  InvalidConfiguration
  InvalidBudget
  ClockRegression
  Capacity
  UnknownGrant
  Inactive(Status)
  InsufficientUnits
  Decode(@codec.RequestError)
  Rejected(@delegation.GrantError)
}

///|
/// The log contains no token, key, request path or tenant.
pub(all) enum Action {
  Issued
  Consumed
  Cancelled
  Refused
}

///|
/// One entry in the bounded audit history.
pub struct Event {
  at : Int64
  identifier : Bytes
  action : Action
  units : Int64
}

///|
/// Create a bounded store. Use a dedicated random 32-byte key and a fresh
/// 16-byte prefix. Set history_limit to zero to disable the local log.
pub fn Store::new(
  key~ : Bytes,
  prefix~ : Bytes,
  capacity~ : Int32 = 1024,
  history_limit~ : Int32 = 128,
) -> Store raise StateError {
  guard key.length() == 32 &&
    prefix.length() == 16 &&
    capacity > 0 &&
    capacity <= 100000 &&
    history_limit >= 0 &&
    history_limit <= 10000 else {
    raise InvalidConfiguration
  }
  {
    key,
    prefix,
    capacity,
    history_limit,
    entries: {},
    log: [],
    cursor: 0,
    clock: 0L,
    sequence: 0L,
  }
}

///|
fn Store::advance(self : Store, now : Int64) -> Unit raise StateError {
  guard now >= self.clock else { raise ClockRegression }
  self.clock = now
}

///|
fn Store::record(
  self : Store,
  identifier : Bytes,
  action : Action,
  units : Int64,
) -> Unit {
  if self.history_limit == 0 {
    return
  }
  let event : Event = { at: self.clock, identifier, action, units, }
  if self.log.length() < self.history_limit {
    self.log.push(event)
  } else {
    self.log[self.cursor] = event
    self.cursor = (self.cursor + 1) % self.history_limit
  }
}

///|
/// Return retained events oldest first, independently of later mutations.
pub fn Store::history(self : Store) -> Array[Event] {
  Array::makei(self.log.length(), i => {
    self.log[(self.cursor + i) % self.log.length()]
  })
}

///|
/// Number of records including tombstones not collected yet.
pub fn Store::size(self : Store) -> Int32 {
  self.entries.length()
}

///|
/// Delete expired entries only and return the number removed.
pub fn Store::collect(self : Store, now~ : Int64) -> Int32 raise StateError {
  self.advance(now)
  let before = self.entries.length()
  self.entries.retain((_, entry) => entry.expires_at > now)
  before - self.entries.length()
}

///|
/// Issue a scoped root and register two independent lifetime limits.
/// The per-request limit on the signed scope remains effective as well.
pub fn Store::issue(
  self : Store,
  scope~ : @delegation.Scope,
  now~ : Int64,
  requests~ : Int32,
  units~ : Int64,
) -> @token.Macaroon raise StateError {
  self.advance(now)
  guard requests > 0 && units > 0 && scope.expires_at > now else {
    raise InvalidBudget
  }
  if self.entries.length() >= self.capacity {
    ignore(self.collect(now~))
  }
  guard self.entries.length() < self.capacity &&
    self.sequence < 9223372036854775807L else {
    raise Capacity
  }
  let next = self.sequence + 1L
  let identifier = self.prefix + @utf8.encode(next.to_string())
  let grant = @delegation.issue(key=self.key, identifier~, scope~) catch {
    e => raise Rejected(e)
  }
  self.sequence = next
  self.entries[identifier] = {
    remaining_requests: requests,
    remaining_units: units,
    expires_at: scope.expires_at,
    revoked: false,
  }
  self.record(identifier, Issued, 0L)
  grant
}

///|
/// Read a stored balance by a trusted root identifier.
pub fn Store::balance(
  self : Store,
  identifier : Bytes,
) -> Balance raise StateError {
  guard self.entries.get(identifier) is Some(entry) else { raise UnknownGrant }
  entry
}

///|
/// Report lifetime state only. Individual scopes can expire sooner.
pub fn Balance::status(self : Balance, now~ : Int64) -> Status {
  if now >= self.expires_at {
    Expired
  } else if self.revoked {
    Revoked
  } else if self.remaining_requests == 0 || self.remaining_units == 0 {
    Exhausted
  } else {
    Active
  }
}

///|
/// Revoke a root and its derived copies. Repeated revocation returns false.
pub fn Store::revoke(
  self : Store,
  identifier : Bytes,
  now~ : Int64,
) -> Bool raise StateError {
  self.advance(now)
  let entry = self.balance(identifier)
  if entry.revoked {
    return false
  }
  guard now < entry.expires_at else { raise Inactive(Expired) }
  self.entries[identifier] = { ..entry, revoked: true, }
  self.record(identifier, Cancelled, 0L)
  true
}

///|
fn Store::evaluate(
  self : Store,
  token : @token.Macaroon,
  id : Bytes,
  request : @delegation.Request,
  proofs : Array[@token.Macaroon],
) -> Balance raise StateError {
  let entry = self.balance(id)
  let status = entry.status(now=request.now)
  guard status is Active else { raise Inactive(status) }
  @delegation.authorize(
    token,
    key=self.key,
    expected_identifier=id,
    request~,
    discharges=proofs,
  ) catch {
    e => raise Rejected(e)
  }
  // Each operation has a strictly positive cost after delegation checks.
  // Work on a local balance so a failing last item cannot partially charge.
  let mut left = entry.remaining_units
  for op in request.operations {
    guard op.units <= left else { raise InsufficientUnits }
    left -= op.units
  }
  {
    ..entry,
    remaining_requests: entry.remaining_requests - 1,
    remaining_units: left,
  }
}

///|
fn Store::refuse(self : Store, id : Bytes) -> Unit {
  if self.entries.contains(id) {
    self.record(id, Refused, 0L)
  }
}

///|
/// Decode a bounded group of v1, binary v2 or v2 JSON records, then
/// verify and charge as in consume. Defaults are 16 proofs, 16 KiB per
/// record and 64 KiB in total. A decoding failure advances the trusted
/// clock and records one refusal for a known ID without spending quota.
pub fn Store::consume_wire(
  self : Store,
  root : Bytes,
  expected_identifier~ : Bytes,
  request~ : @delegation.Request,
  discharges~ : Array[Bytes] = [],
  max_discharges~ : Int32 = 16,
  max_record_bytes~ : Int32 = 16384,
  max_total_bytes~ : Int32 = 65536,
) -> Balance raise StateError {
  self.advance(request.now)
  let (token, proofs) = @codec.decode_request(
    root,
    discharges~,
    max_discharges~,
    max_record_bytes~,
    max_total_bytes~,
  ) catch {
    e => {
      self.refuse(expected_identifier)
      raise Decode(e)
    }
  }
  self.charge(token, expected_identifier, request, proofs)
}

///|
/// Verify all operations and charge exactly once on success. Supply the ID
/// and request facts from trusted server state. Call synchronously before
/// performing work. No caller callbacks run during the check and commit.
pub fn Store::consume(
  self : Store,
  token : @token.Macaroon,
  expected_identifier~ : Bytes,
  request~ : @delegation.Request,
  discharges~ : Array[@token.Macaroon] = [],
) -> Balance raise StateError {
  self.advance(request.now)
  self.charge(token, expected_identifier, request, discharges)
}

///|
fn Store::charge(
  self : Store,
  token : @token.Macaroon,
  expected_identifier : Bytes,
  request : @delegation.Request,
  discharges : Array[@token.Macaroon],
) -> Balance raise StateError {
  errdefer self.refuse(expected_identifier)
  let next = self.evaluate(token, expected_identifier, request, discharges)
  let charged = self.balance(expected_identifier).remaining_units -
    next.remaining_units
  self.entries[expected_identifier] = next
  self.record(expected_identifier, Consumed, charged)
  next
}
