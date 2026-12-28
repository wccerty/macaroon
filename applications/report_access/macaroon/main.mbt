///|
const Usage = "macaroon issue ID AUDIENCE METHOD PATH TTL | verify ID AUDIENCE METHOD PATH | shorten TTL\nUse MACAROON_KEY_HEX for issue/verify and MACAROON_TOKEN for verify/shorten. TTL: 1..3600 seconds."

///|
fn key() -> Bytes raise @access.AccessError {
  @access.read_key(@env.get_env_var("MACAROON_KEY_HEX").unwrap_or(""))
}

///|
fn credential() -> String raise @access.AccessError {
  guard @env.get_env_var("MACAROON_TOKEN") is Some(value) && !value.is_empty() else {
    raise @access.BadInput
  }
  value
}

///|
fn run(args : Array[String]) -> String raise @access.AccessError {
  let now = @env.now().reinterpret_as_int64() / 1000L
  match args {
    [_, "--help"] | [_, "-h"] => Usage
    [_, "issue", id, service, verb, path, ttl] => {
      let scope = @access.scope(id, service, verb, path)
      @access.issue(scope, key(), now, @access.count(ttl, 3600))
    }
    [_, "shorten", ttl] =>
      @access.shorten(credential(), now, @access.count(ttl, 3600))
    [_, "verify", id, service, verb, path] => {
      let scope = @access.scope(id, service, verb, path)
      @access.verify(scope, credential(), key(), now)
      "ALLOW"
    }
    _ => raise @access.BadInput
  }
}

///|
fn main {
  let out = run(@env.args()) catch {
    Denied => {
      println("DENY")
      @env.exit(1)
    }
    BadInput => {
      println(Usage)
      @env.exit(2)
    }
  }
  println(out)
}
