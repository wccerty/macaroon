///|
const Help = "macaroon-grant delegate ID AUDIENCE TENANT METHODS TREE TTL MAX_UNITS\nmacaroon-grant attenuate VERB EXACT_PATH TTL MAX_UNITS\nmacaroon-grant verify ID AUDIENCE TENANT VERB PATH UNITS\nMethods: comma-separated, sorted. TTL: 1..86400 seconds. Use MACAROON_KEY_HEX for delegate/verify and MACAROON_TOKEN for attenuate/verify."

///|
fn key() -> Bytes raise {
  let text = @env.get_env_var("MACAROON_KEY_HEX").unwrap_or("")
  guard text.length() == 64 else { fail("key") }
  @hex.decode(text)
}

///|
fn number(s : String) -> Int64 raise {
  guard s.length() <= 19 &&
    !s.is_empty() &&
    !s.has_prefix("0") &&
    s.all(c => c >= '0' && c <= '9') else {
    fail("number")
  }
  @string.parse_int64(s, radix=10)
}

///|
fn deadline(now : Int64, ttl : String) -> Int64 raise {
  let lifetime = number(ttl)
  guard lifetime <= 86400L else { fail("ttl") }
  now + lifetime
}

///|
fn incoming() -> @token.Macaroon raise {
  guard @env.get_env_var("MACAROON_TOKEN") is Some(text) && !text.is_empty() else {
    fail("token")
  }
  @codec.decode_v2_base64(text, max_chars=16384)
}

///|
fn encode(m : @token.Macaroon) -> String raise {
  let wire = @codec.encode_v2_base64(m)
  guard wire.length() <= 16384 else { fail("length") }
  wire
}

///|
fn command() -> String raise {
  let now = @env.now().reinterpret_as_int64() / 1000L
  match @env.args() {
    [_, "--help"] => Help
    [_, "delegate", id, audience, tenant, verbs, path, ttl, units] => {
      guard !id.is_empty() && id.length() <= 128 && verbs.length() <= 271 else {
        fail("parameters")
      }
      let methods = verbs.split(",").map(s => s.to_owned()).to_array()
      let scope : @delegation.Scope = {
        audience,
        tenant,
        methods: ReadOnlyArray::from_array(methods),
        resource: Subtree(path),
        not_before: now,
        expires_at: deadline(now, ttl),
        max_units: number(units),
      }
      encode(@delegation.issue(key=key(), identifier=@utf8.encode(id), scope~))
    }
    [_, "attenuate", verb, path, ttl, units] => {
      let parent = incoming()
      let scope = @delegation.inspect_unverified(parent)
      let until = deadline(now, ttl)
      guard now < scope.expires_at else { fail("expired") }
      encode(
        @delegation.attenuate(parent, scope={
          ..scope,
          methods: [verb],
          resource: Exact(path),
          max_units: number(units),
          expires_at: if until < scope.expires_at {
            until
          } else {
            scope.expires_at
          },
        }),
      )
    }
    [_, "verify", id, audience, tenant, verb, path, units] => {
      guard !id.is_empty() && id.length() <= 128 else { fail("id") }
      let secret = key()
      let cost = number(units)
      guard @env.get_env_var("MACAROON_TOKEN") is Some(text) && !text.is_empty() else {
        fail("token")
      }
      let grant = @codec.decode_v2_base64(text, max_chars=16384) catch {
        _ => return "DENY"
      }
      @delegation.authorize(
        grant,
        key=secret,
        expected_identifier=@utf8.encode(id),
        request={
          audience,
          tenant,
          now,
          operations: [{ verb, path, units: cost, }],
        },
      ) catch {
        InvalidRequest => fail("request")
        _ => return "DENY"
      }
      "ALLOW"
    }
    _ => fail("arguments")
  }
}

///|
fn main {
  let output = command() catch {
    _ => {
      println(Help)
      @env.exit(2)
    }
  }
  println(output)
  if output == "DENY" {
    @env.exit(1)
  }
}
