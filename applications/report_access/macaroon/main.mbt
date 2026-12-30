///|
const Usage = "macaroon [--json] [--stdin] COMMAND\n  issue ID AUDIENCE METHOD PATH TTL\n  verify ID AUDIENCE METHOD PATH\n  shorten TTL\n  inspect [v1|v2|json] | check [v1|v2|json]\n  convert FROM TO\n  batch-verify ID AUDIENCE METHOD PATH --stdin\n  version | --help\nUse MACAROON_KEY_HEX for issue/verify and MACAROON_TOKEN or --stdin for credentials. v2 is Base64url. TTL: 1..3600 seconds."

///|
fn key() -> Bytes raise @access.AccessError {
  @access.read_key(@env.get_env_var("MACAROON_KEY_HEX").unwrap_or(""))
}

///|
async fn input() -> String {
  let data = @buffer.Buffer()
  while @stdio.stdin.read() is Some(chunk) {
    guard chunk.length() <= 524544 - data.length() else {
      raise @access.BadInput
    }
    data.write_bytesview(chunk)
  }
  @utf8.decode(data.to_bytes(), ignore_bom=false)
}

///|
fn credential(
  wire : String,
  format : String,
) -> @token.Macaroon raise @access.AccessError {
  guard !wire.is_empty() && wire.length() <= 65536 else {
    raise @access.BadInput
  }
  match format {
    "v1" => @codec.decode_v1(wire) catch { _ => raise @access.Denied }
    "v2" =>
      @codec.decode_v2_base64(wire, max_chars=65536) catch {
        _ => raise @access.Denied
      }
    "json" => @codec.decode_json(wire) catch { _ => raise @access.Denied }
    _ => raise @access.BadInput
  }
}

///|
fn convert(
  m : @token.Macaroon,
  format : String,
) -> String raise @access.AccessError {
  let text = match format {
    "v1" => @codec.encode_v1(m) catch { _ => raise @access.BadInput }
    "v2" => @codec.encode_v2_base64(m) catch { _ => raise @access.BadInput }
    "json" => @codec.encode_json(m) catch { _ => raise @access.BadInput }
    _ => raise @access.BadInput
  }
  guard credential(text, format) == m else { raise @access.BadInput }
  text
}

///|
fn describe(m : @token.Macaroon) -> Json {
  let mut proofs = 0
  for c in m.caveats {
    if c.vid is Some(_) {
      proofs += 1
    }
  }
  {
    "verified": false,
    "identifier_hex": @hex.encode(m.identifier),
    "conditions": m.caveats.length(),
    "third_party": proofs,
    "has_location": m.location is Some(_),
  }
}

///|
fn batch(
  wire : String,
  scope : @access.Scope,
  secret : Bytes,
  now : Int64,
) -> (String, Int32) raise @access.AccessError {
  let results : Array[Json] = []
  let mut denied = 0
  for line in wire.split("\n") {
    let record = line.trim_end(chars="\r").to_owned()
    guard results.length() < 128 && !record.is_empty() else {
      raise @access.BadInput
    }
    let allow = try {
      @access.verify(scope, record, secret, now)
      true
    } catch {
      Denied => false
      BadInput => raise @access.BadInput
    }
    if !allow {
      denied += 1
    }
    results.push({ "line": results.length() + 1, "allow": allow })
  }
  let body : Json = {
    "results": results,
    "allowed": results.length() - denied,
    "denied": denied,
  }
  (body.stringify(), if denied == 0 { 0 } else { 1 })
}

///|
fn run(
  args : Array[String],
  wire : String,
  stdin : Bool,
  json : Bool,
) -> (String, Int32) raise @access.AccessError {
  let now = @env.now().reinterpret_as_int64() / 1000L
  let out = match args {
    ["--help"] | ["-h"] => Usage
    ["version"] | ["--version"] => "macaroon CLI (wccerty/macaroon 0.4.0)"
    ["issue", id, service, verb, path, ttl] if !stdin => {
      let scope = @access.scope(id, service, verb, path)
      @access.issue(scope, key(), now, @access.count(ttl, 3600))
    }
    ["shorten", ttl] if !wire.is_empty() =>
      @access.shorten(wire, now, @access.count(ttl, 3600))
    ["verify", id, service, verb, path] if !wire.is_empty() => {
      let scope = @access.scope(id, service, verb, path)
      @access.verify(scope, wire, key(), now)
      "ALLOW"
    }
    ["batch-verify", id, service, verb, path] if stdin && !wire.is_empty() =>
      return batch(wire, @access.scope(id, service, verb, path), key(), now)
    ["convert", from, to] => convert(credential(wire, from), to)
    ["inspect"] | ["inspect", _] =>
      return (
        describe(credential(wire, args.get(1).unwrap_or("v2"))).stringify(),
        0,
      )
    ["check"] | ["check", _] => {
      ignore(credential(wire, args.get(1).unwrap_or("v2")))
      "VALID_FORMAT_ONLY"
    }
    _ => raise @access.BadInput
  }
  if json {
    let body : Json = { "ok": true, "result": out }
    (body.stringify(), 0)
  } else {
    (out, 0)
  }
}

///|
async fn main {
  let args : Array[String] = []
  let mut json = false
  let mut stdin = false
  for i, arg in @env.args() {
    if i == 0 {
      continue
    }
    match arg {
      "--json" if !json => json = true
      "--stdin" if !stdin => stdin = true
      _ => args.push(arg)
    }
  }
  let (out, status) = try {
    let wire = if stdin {
      let data = input()
      data
      .strip_suffix("\n")
      .map(s => s.trim_end(chars="\r").to_owned())
      .unwrap_or(data)
    } else {
      @env.get_env_var("MACAROON_TOKEN").unwrap_or("")
    }
    run(args, wire, stdin, json)
  } catch {
    @access.Denied =>
      (if json { "{\"ok\":false,\"result\":\"DENY\"}" } else { "DENY" }, 1)
    _ =>
      (
        if json {
          "{\"ok\":false,\"error\":\"invalid_input\"}"
        } else {
          Usage
        },
        2,
      )
  }
  println(out)
  if status != 0 {
    @env.exit(status)
  }
}
