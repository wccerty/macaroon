///|
/// Request limits are checked before any wire record is decoded.
/// TooManyDischarges carries (actual, limit), RequestTooLarge the total byte
/// limit. InvalidDischarge carries a zero-based input index and the wire error.
#derive(Eq)
pub suberror RequestError {
  InvalidLimits
  TooManyDischarges(Int32, Int32)
  RequestTooLarge(Int32)
  InvalidRoot(WireError)
  InvalidDischarge(Int32, WireError)
}

///|
/// Decode a root and ordered discharges, each in any supported wire format.
/// All limits are inclusive and nonnegative. The root counts toward the byte
/// budget but not the discharge count. Duplicate records count separately.
/// max_record_bytes optionally bounds each record, including the root.
/// pymacaroons applies to every JSON record. Verify the result before use.
///
/// ```moonbit check
/// test {
///   let m = @token.issue(key=b"demo", identifier=b"report-7")
///   let (root, proofs) = @codec.decode_request(
///     @codec.encode(m, V2),
///     discharges=[],
///     max_discharges=4,
///     max_total_bytes=8192,
///   )
///   assert_true(root == m && proofs.is_empty())
/// }
/// ```
pub fn decode_request(
  root : Bytes,
  discharges~ : Array[Bytes],
  max_discharges~ : Int32,
  max_total_bytes~ : Int32,
  max_record_bytes? : Int32,
  pymacaroons~ : Bool = false,
) -> (@token.Macaroon, Array[@token.Macaroon]) raise RequestError {
  guard max_discharges >= 0 &&
    max_total_bytes >= 0 &&
    max_record_bytes.unwrap_or(0) >= 0 else {
    raise InvalidLimits
  }
  guard discharges.length() <= max_discharges else {
    raise TooManyDischarges(discharges.length(), max_discharges)
  }
  if max_record_bytes is Some(limit) && root.length() > limit {
    raise InvalidRoot(InputTooLarge(root.length(), limit))
  }
  // Subtract only within the remaining budget. A sum of Int32 lengths
  // could wrap even when the caller reuses just one buffer many times.
  let mut remaining = max_total_bytes - root.length()
  guard remaining >= 0 else { raise RequestTooLarge(max_total_bytes) }
  for i, wire in discharges {
    if max_record_bytes is Some(limit) && wire.length() > limit {
      raise InvalidDischarge(i, InputTooLarge(wire.length(), limit))
    }
    guard wire.length() <= remaining else {
      raise RequestTooLarge(max_total_bytes)
    }
    remaining -= wire.length()
  }
  let grant = decode(root, pymacaroons~) catch { e => raise InvalidRoot(e) }
  let proofs = []
  for i, wire in discharges {
    let proof = decode(wire, pymacaroons~) catch {
      e => raise InvalidDischarge(i, e)
    }
    proofs.push(proof)
  }
  (grant, proofs)
}
