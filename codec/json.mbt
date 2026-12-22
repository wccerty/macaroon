///|
/// Compact uses readable identifiers where possible and Base64 for signatures and VIDs.
pub(all) enum BinaryEncoding {
  Compact
  Hex
  Base64
}

///|
fn put(
  obj : Map[String, Json],
  name : String,
  data : Bytes,
  mode : BinaryEncoding,
) -> Unit {
  if mode is Hex {
    obj[name + "hex"] = Json::string(@hex.encode(data))
    return
  }
  if mode is Compact && (name == "i" || name == "l") {
    try {
      let value = text(data)
      obj[name] = Json::string(value)
      return
    } catch {
      _ => ()
    }
  }
  obj[name + "64"] = Json::string(b64(data))
}

///|
/// Write v2 JSON with explicit version and caveat array. The mode controls
/// identifiers, VIDs and signatures. Locations always use compact encoding.
pub fn encode_json(
  m : @token.Macaroon,
  mode~ : BinaryEncoding = Compact,
) -> String raise WireError {
  let root : Map[String, Json] = { "v": Json::number(2) }
  if m.location is Some(l) {
    put(root, "l", l, Compact)
  }
  put(root, "i", m.identifier, mode)
  let cs : Array[Json] = []
  for c in m.caveats {
    let fields : Map[String, Json] = Map([])
    if c.location is Some(l) {
      put(fields, "l", l, Compact)
    }
    put(fields, "i", c.identifier, mode)
    if c.vid is Some(vid) {
      put(fields, "v", vid, mode)
    }
    cs.push(Json::object(fields))
  }
  root["c"] = Json::array(cs)
  put(root, "s", signature(m.signature), mode)
  Json::object(root).stringify(escape_slash=false)
}

///|
fn read_data(
  fields : Map[String, Json],
  name : String,
) -> Bytes? raise WireError {
  let mut data = None
  for suffix in ["", "64", "hex", "16"] {
    let field = name + suffix
    if fields.remove_and_get(field) is Some(value) {
      guard data is None else { raise Conflict(name) }
      guard value is String(s) else { raise BadField(field) }
      data = Some(
        match suffix {
          "" => @utf8.encode(s)
          "64" => unbase(s)
          _ => unhex(s)
        },
      )
    }
  }
  data
}

///|
fn required(fields : Map[String, Json], key : String) -> Bytes raise WireError {
  guard read_data(fields, key) is Some(value) else { raise BadField(key) }
  value
}

///|
fn exhausted(fields : Map[String, Json]) -> Unit raise WireError {
  for key, _ in fields {
    raise BadField(key)
  }
}

///|
/// The JSON parser checks escaped surrogates. A native String passed through
/// an FFI can also contain a raw, unpaired UTF-16 unit. Reject it before any
/// backend can replace it or trap while encoding the signed bytes.
fn validate_units(s : String) -> Unit raise WireError {
  let mut pending = false
  for unit in s.code_units() {
    if pending {
      guard unit.is_trailing_surrogate() else { raise BadJson }
      pending = false
    } else {
      guard !unit.is_trailing_surrogate() else { raise BadJson }
      pending = unit.is_leading_surrogate()
    }
  }
  guard !pending else { raise BadJson }
}

///|
/// Decode one v2 JSON object without verifying its signature. Reject duplicate
/// or conflicting fields. Set pymacaroons=true to allow an omitted version
/// or caveat array (defaults to version 2 or an empty array respectively).
pub fn decode_json(
  s : String,
  pymacaroons~ : Bool = false,
) -> @token.Macaroon raise WireError {
  validate_units(s)
  parse_json(s, pymacaroons~)
}

///|
/// Input is known to be well-formed Unicode (from strict UTF-8 or validate_units).
fn parse_json(
  s : String,
  pymacaroons~ : Bool,
) -> @token.Macaroon raise WireError {
  let doc = @json.parse(
    s,
    reject_duplicate_keys=true,
    preserve_number_repr=true,
  ) catch {
    _ => raise BadJson
  }
  guard doc is Object(root) else { raise BadJson }
  match root.remove_and_get("v") {
    Some(String("2")) | Some(Number(_, repr=Some("2"))) => ()
    None if pymacaroons => ()
    _ => raise BadField("v")
  }
  let location = read_data(root, "l")
  let identifier = required(root, "i")
  let sig = signature(required(root, "s"))
  let items = match root.remove_and_get("c") {
    Some(Array(items)) => items
    None if pymacaroons => []
    _ => raise BadField("c")
  }
  exhausted(root)
  let cs : Array[@token.Caveat] = []
  for item in items {
    guard item is Object(fields) else { raise BadField("c") }
    let cid = required(fields, "i")
    let vid = read_data(fields, "v")
    let hint = read_data(fields, "l")
    exhausted(fields)
    cs.push({ location: hint, identifier: cid, vid, })
  }
  {
    location,
    identifier,
    caveats: ReadOnlyArray::from_array(cs),
    signature: sig,
  }
}
