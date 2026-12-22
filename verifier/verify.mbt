///|
/// Condition and discharge errors carry the zero-based caveat index in the failing token.
#derive(Eq)
pub suberror Denied {
  BadSignature
  WrongIdentifier
  WrongLocation
  Unsatisfied(Int32)
  MissingDischarge(Int32)
  InvalidBox(Int32)
  BadBinding
  Cycle
  WorkLimit
}

///|
const MAX_CHECKS = 4096

///|
const MAX_DEPTH = 64

///|
priv struct Request {
  root : Bytes
  proofs : Map[Bytes, Array[Int32]]
  discharges : Array[@token.Macaroon]
  exact : Map[Bytes, Unit]
  general : (Bytes) -> Bool
  check_locations : (@token.Macaroon) -> Bool
  active : Array[Bool]
  mut remaining : Int32
}

///|
/// Verify a root token with the raw issuing key. Success returns Unit.
/// Each first-party condition must match exact or pass general (default deny).
/// Each third-party condition requires a valid discharge bound to this root.
/// Supply request facts from trusted context. Callbacks must be pure predicates.
/// If set, expected_identifier is a trusted root ID, independent of any discharge CID.
/// check_locations may pin unsigned location and CL hints to trusted configuration.
/// It runs after signature verification for the root and each candidate proof.
/// Each matching discharge is evaluated, including alternatives with the same CID.
/// WorkLimit aborts the entire request beyond 4096 checks including the root
/// or 64 discharge levels. Limit total input bytes separately.
///
/// ```moonbit check
/// test {
///   let key = b"demo only"
///   let root = @token.issue(key~, identifier=b"report-7")
///   let link = root.restrict(b"method = GET")
///   @verifier.verify(link, key~, expected_identifier=b"report-7", exact=[
///     b"method = GET",
///   ])
/// }
/// ```
pub fn verify(
  root : @token.Macaroon,
  key~ : Bytes,
  expected_identifier? : Bytes,
  check_locations~ : (@token.Macaroon) -> Bool = _ => true,
  exact~ : Array[Bytes] = [],
  general~ : (Bytes) -> Bool = _ => false,
  discharges~ : Array[@token.Macaroon] = [],
) -> Unit raise Denied {
  let keys = authenticate(root, @crypto.derive_key(key), None)
  if expected_identifier is Some(id) && root.identifier != id {
    raise WrongIdentifier
  }
  let facts : Map[Bytes, Unit] = Map([])
  for fact in exact {
    facts[fact] = ()
  }
  let proofs : Map[Bytes, Array[Int32]] = Map([])
  let discharges = if keys.is_empty() { [] } else { discharges.copy() }
  for i, d in discharges {
    match proofs.get(d.identifier) {
      Some(indices) => indices.push(i)
      None => proofs[d.identifier] = [i]
    }
  }
  let req : Request = {
    root: root.signature,
    proofs,
    discharges,
    exact: facts,
    general,
    check_locations,
    active: Array::make(discharges.length(), false),
    remaining: MAX_CHECKS - 1,
  }
  req.check(root, keys, 0)
}

///|
/// Retain only the signing keys needed for the VID checks in the next pass.
fn authenticate(
  m : @token.Macaroon,
  derived : Bytes,
  root : Bytes?,
) -> Array[Bytes] raise Denied {
  // Public structs can also come directly from callers, bypassing the codecs.
  guard m.signature.length() == 32 else {
    if root is None {
      raise BadSignature
    } else {
      raise BadBinding
    }
  }
  // Check the entire chain before passing any predicates to application code.
  let mut sig = @crypto.hmac(derived, m.identifier)
  let keys : Array[Bytes] = []
  for caveat in m.caveats {
    if caveat.vid is Some(_) {
      keys.push(sig)
    }
    sig = caveat.update(sig)
  }
  match root {
    None => {
      guard @crypto.equal(sig, m.signature) else { raise BadSignature }
    }
    Some(r) => {
      guard @crypto.equal(@token.bind(r, sig), m.signature) else {
        raise BadBinding
      }
    }
  }
  keys
}

///|
fn Request::check(
  self : Request,
  m : @token.Macaroon,
  keys : Array[Bytes],
  depth : Int32,
) -> Unit raise Denied {
  guard (self.check_locations)(m) else { raise WrongLocation }
  let mut next = 0
  for i, c in m.caveats {
    match c.vid {
      None => {
        guard self.exact.contains(c.identifier) || (self.general)(c.identifier) else {
          raise Unsatisfied(i)
        }
      }
      Some(vid) => {
        guard @crypto.unseal(keys[next], vid) is Some(key) else {
          raise InvalidBox(i)
        }
        next += 1
        guard self.proofs.get(c.identifier) is Some(matches) else {
          raise MissingDischarge(i)
        }
        let mut ok = false
        let mut reason : Denied = Cycle
        for index in matches {
          if self.active[index] {
            continue
          }
          guard depth < MAX_DEPTH && self.remaining > 0 else { raise WorkLimit }
          self.remaining -= 1
          self.active[index] = true
          try {
            let proof = self.discharges[index]
            let child_keys = authenticate(proof, key, Some(self.root))
            self.check(proof, child_keys, depth + 1)
            ok = true
          } catch {
            WorkLimit => raise WorkLimit
            e => reason = e
          }
          self.active[index] = false
        }
        guard ok else { raise reason }
      }
    }
  }
}
