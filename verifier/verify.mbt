///|
/// Condition and discharge errors carry the zero-based caveat index in the failing token.
#derive(Eq)
pub suberror Denied {
  BadSignature
  Unsatisfied(Int32)
  MissingDischarge(Int32)
  InvalidBox(Int32)
  BadBinding
  Cycle
  WorkLimit
}

///|
priv struct Request {
  root : Bytes
  proofs : Map[Bytes, Array[Int32]]
  discharges : Array[@token.Macaroon]
  exact : Array[Bytes]
  general : (Bytes) -> Bool
  active : Array[Bool]
  mut remaining : Int32
}

///|
/// Supply request facts from trusted context. Callbacks must be pure predicates.
/// Each matching discharge is evaluated, including alternatives with the same CID.
pub fn verify(
  root : @token.Macaroon,
  key~ : Bytes,
  exact~ : Array[Bytes] = [],
  general~ : (Bytes) -> Bool = _ => false,
  discharges~ : Array[@token.Macaroon] = [],
) -> Unit raise Denied {
  let proofs : Map[Bytes, Array[Int32]] = Map([])
  for i, d in discharges {
    match proofs.get(d.identifier) {
      Some(indices) => indices.push(i)
      None => proofs[d.identifier] = [i]
    }
  }
  let req : Request = {
    root: root.signature,
    proofs,
    discharges: discharges.copy(),
    exact: exact.copy(),
    general,
    active: Array::make(discharges.length(), false),
    remaining: 4096,
  }
  req.check(root, @crypto.derive_key(key), 0)
}

///|
fn Request::check(
  self : Request,
  m : @token.Macaroon,
  derived : Bytes,
  depth : Int32,
) -> Unit raise Denied {
  guard depth <= 64 && self.remaining > 0 else { raise WorkLimit }
  self.remaining -= 1
  // Check the entire chain before passing any predicates to application code.
  let mut sig = @crypto.hmac(derived, m.identifier)
  let keys : Array[Bytes] = []
  for caveat in m.caveats {
    if caveat.vid is Some(_) {
      keys.push(sig)
    }
    sig = caveat.update(sig)
  }
  if depth == 0 {
    guard @crypto.equal(sig, m.signature) else { raise BadSignature }
  } else {
    guard @crypto.equal(@token.bind(self.root, sig), m.signature) else {
      raise BadBinding
    }
  }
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
          self.active[index] = true
          try {
            self.check(self.discharges[index], key, depth + 1)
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
