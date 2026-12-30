///|
#derive(FromJson)
priv struct Input {
  action : String
  seed : String
  now : Int32
  tenant : String
  verb : String
  path : String
  units : Int32
  limit : Int32
}

///|
priv struct Session {
  store : @state.Store
  root : @token.Macaroon
  mut token : @token.Macaroon
  mut limit : Int32
  mut now : Int32
}

///|
priv struct Port {
  input : @buffer.Buffer
  mut overflow : Bool
  mut session : Session?
  mut output : Bytes
}

///|
let port : Port = {
  input: @buffer.Buffer(),
  overflow: false,
  session: None,
  output: b"",
}

///|
fn create(seed : String) -> Session raise {
  guard seed.length() == 96 else { fail("seed") }
  let bytes = @hex.decode(seed)
  let store = @state.Store::new(
    key=bytes[:32].to_owned(),
    prefix=bytes[32:].to_owned(),
  )
  let root = store.issue(
    scope={
      audience: "reports",
      tenant: "north",
      methods: ["GET", "POST"],
      resource: Subtree("/reports"),
      not_before: 0L,
      expires_at: 600L,
      max_units: 120L,
    },
    now=0L,
    requests=3,
    units=120L,
  )
  { store, root, token: root, limit: 120, now: 0, }
}

///|
fn response(s : Session, result : String) -> Json raise {
  let balance = s.store.balance(s.root.identifier)
  let now = s.now.to_int64()
  let scope = @delegation.inspect_unverified(s.token)
  let status = match balance.status(now~) {
    Revoked => "revoked"
    Expired => "expired"
    Exhausted => "exhausted"
    Active => if now >= scope.expires_at { "expired" } else { "active" }
  }
  let token = @codec.encode_v2_base64(s.token)
  {
    "status": status,
    "result": if result == "denied" && status == "expired" {
      "expired"
    } else {
      result
    },
    "now": s.now,
    "limit": s.limit,
    "requests": balance.remaining_requests,
    "units": balance.remaining_units.to_int(),
    "expires": scope.expires_at.to_int(),
    "delegated": s.token.caveats.length() > 1,
    "token": token,
    "conditions": s.token.caveats.length(),
  }
}

///|
fn dispatch(cmd : Input) -> Json raise {
  if cmd.action == "issue" {
    let s = create(cmd.seed)
    port.session = Some(s)
    return response(s, "issued")
  }
  guard port.session is Some(s) else { fail("session") }
  guard cmd.now >= s.now && cmd.now <= 600 else { fail("time") }
  s.now = cmd.now
  let now = cmd.now.to_int64()
  match cmd.action {
    "time" => response(s, "advanced")
    "revoke" => {
      ignore(s.store.revoke(s.root.identifier, now~))
      response(s, "revoked")
    }
    "narrow" => {
      guard cmd.limit > 0 && cmd.limit <= s.limit && now < 300L else {
        return response(s, "invalid_limit")
      }
      s.token = @delegation.attenuate(s.token, scope={
        audience: "reports",
        tenant: "north",
        methods: ["GET"],
        resource: Subtree("/reports/sales"),
        not_before: 0L,
        expires_at: 300L,
        max_units: cmd.limit.to_int64(),
      })
      s.limit = cmd.limit
      response(s, "narrowed")
    }
    "verify" => {
      let result = try {
        ignore(
          s.store.consume(s.token, expected_identifier=s.root.identifier, request={
            audience: "reports",
            tenant: cmd.tenant,
            now,
            operations: [
              { verb: cmd.verb, path: cmd.path, units: cmd.units.to_int64(), },
            ],
          }),
        )
        "allowed"
      } catch {
        Inactive(Revoked) => "revoked"
        Inactive(Expired) => "expired"
        Inactive(Exhausted) => "exhausted"
        InsufficientUnits => "quota"
        Rejected(InvalidRequest) => "invalid"
        _ => "denied"
      }
      response(s, result)
    }
    _ => fail("command")
  }
}

///|
/// Feed a single UTF-8 byte. Oversized messages are discarded at dispatch.
#export_name("feed")
pub fn feed(byte : Int32) -> Unit {
  if port.input.length() >= 4096 || byte < 0 || byte > 255 {
    port.overflow = true
  } else {
    port.input.write_byte(byte.to_byte())
  }
}

///|
/// Process one command, returning the UTF-8 response size.
#export_name("run")
pub fn execute() -> Int32 {
  let result : Json = try {
    guard !port.overflow else { fail("size") }
    let cmd : Input = @json.from_json(
      @json.parse(
        @utf8.decode(port.input.to_bytes()),
        reject_duplicate_keys=true,
      ),
    )
    dispatch(cmd)
  } catch {
    _ => { "result": "error" }
  }
  port.input.reset()
  port.overflow = false
  port.output = @utf8.encode(result.stringify())
  port.output.length()
}

///|
/// Read a response byte, with -1 denoting an out-of-range index.
#export_name("read")
pub fn read(index : Int32) -> Int32 {
  guard port.output.get(index) is Some(b) else { return -1 }
  b.to_int()
}
