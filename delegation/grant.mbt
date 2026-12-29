///|
/// Issue a scoped grant. Use a secret and identifier dedicated to this profile.
/// The unrestricted intermediate token is never returned.
pub fn issue(
  key~ : Bytes,
  identifier~ : Bytes,
  scope~ : Scope,
  location? : Bytes,
) -> @token.Macaroon raise GrantError {
  guard !key.is_empty() && !identifier.is_empty() else { raise InvalidIdentity }
  guard scope.valid() else { raise InvalidScope }
  @token.issue(key~, identifier~, location?).restrict(scope.condition())
}

///|
/// Narrow a grant without the issuer key. A wider proposal is rejected.
/// An unchanged scope returns the input. This does not verify the parent.
/// Bind any discharges to the final token after attenuation.
pub fn attenuate(
  root : @token.Macaroon,
  scope~ : Scope,
) -> @token.Macaroon raise GrantError {
  let parent = inspect_unverified(root)
  let shared = parent.intersect(scope)
  guard shared == scope else { raise WouldWiden }
  if shared == parent {
    root
  } else {
    root.restrict(shared.condition())
  }
}

///|
/// Verify the whole batch against each signed grant. The caller supplies
/// a trusted root ID, tenant, route and costs. Unknown predicates fail.
/// Third-party proofs may add restrictions but cannot scope the root.
/// Perform operations only after this call succeeds.
pub fn authorize(
  root : @token.Macaroon,
  key~ : Bytes,
  expected_identifier~ : Bytes,
  request~ : Request,
  discharges~ : Array[@token.Macaroon] = [],
  check_locations~ : (@token.Macaroon) -> Bool = _ => true,
) -> Unit raise GrantError {
  guard !key.is_empty() && !expected_identifier.is_empty() else {
    raise InvalidIdentity
  }
  guard request.valid() else { raise InvalidRequest }
  @verifier.verify(
    root,
    key~,
    expected_identifier~,
    discharges~,
    check_locations~,
    general=condition => {
      parse_condition(condition) is Some(scope) && scope.permits(request)
    },
  ) catch {
    e => raise Denied(e)
  }
  // Every first-party predicate has passed. Require at least one on the
  // authenticated root itself, even if a proof supplied a complete scope.
  for c in root.caveats {
    if c.vid is None {
      return
    }
  }
  raise MissingScope
}

///|
/// Decode a bounded request and verify it in one call. All supplied
/// records count toward the limits, including unused proofs.
/// Defaults allow 16 discharges, 16 KiB per wire record and 64 KiB total.
pub fn authorize_wire(
  root : Bytes,
  key~ : Bytes,
  expected_identifier~ : Bytes,
  request~ : Request,
  discharges~ : Array[Bytes] = [],
  max_discharges~ : Int32 = 16,
  max_record_bytes~ : Int32 = 16384,
  max_total_bytes~ : Int32 = 65536,
  check_locations~ : (@token.Macaroon) -> Bool = _ => true,
) -> Unit raise GrantError {
  let (token, proofs) = @codec.decode_request(
    root,
    discharges~,
    max_discharges~,
    max_record_bytes~,
    max_total_bytes~,
  ) catch {
    e => raise Decode(e)
  }
  authorize(
    token,
    key~,
    expected_identifier~,
    request~,
    discharges=proofs,
    check_locations~,
  )
}
