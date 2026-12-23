///|
/// A location is a routing hint. Only a VID distinguishes a third-party caveat.
#derive(Eq)
pub(all) struct Caveat {
  location : Bytes?
  identifier : Bytes
  vid : Bytes?
}

///|
/// Decoded fields remain untrusted until verified.
#derive(Eq)
pub(all) struct Macaroon {
  location : Bytes?
  identifier : Bytes
  caveats : ReadOnlyArray[Caveat]
  signature : Bytes
}

///|
/// Issue a token with no caveats using a raw secret and an opaque identifier.
/// Use the same constructor for a discharge, with the third party's raw key and CID.
pub fn issue(key~ : Bytes, identifier~ : Bytes, location? : Bytes) -> Macaroon {
  {
    location,
    identifier,
    caveats: [],
    signature: @crypto.hmac(@crypto.derive_key(key), identifier),
  }
}

///|
/// Compute the next signature from the previous one. This does not validate
/// the VID or the authorization condition.
pub fn Caveat::update(self : Caveat, prior : Bytes) -> Bytes {
  match self.vid {
    None => @crypto.hmac(prior, self.identifier)
    Some(vid) => @crypto.hash2(prior, vid, self.identifier)
  }
}

///|
fn append(m : Macaroon, c : Caveat) -> Macaroon {
  {
    ..m,
    caveats: ReadOnlyArray::from_array([..m.caveats, c]),
    signature: c.update(m.signature),
  }
}

///|
/// Return a new token with one more required first-party condition.
/// The verifier compares the exact bytes or passes them to a predicate.
///
/// ```moonbit check
/// test {
///   let root = @token.issue(key=b"demo", identifier=b"reports")
///   let link = root.restrict(b"method = GET")
///   assert_eq(root.caveats.length(), 0)
///   assert_eq(link.caveats.length(), 1)
/// }
/// ```
pub fn Macaroon::restrict(self : Macaroon, condition : Bytes) -> Macaroon {
  append(self, { identifier: condition, location: None, vid: None, })
}

///|
/// Append a batch of first-party conditions in order, retaining duplicates.
/// The signature matches successive restrict calls. Copy the existing caveat
/// list once, and return the original token unchanged for an empty batch.
pub fn Macaroon::restrict_all(
  self : Macaroon,
  conditions : ArrayView[Bytes],
) -> Macaroon {
  if conditions.is_empty() {
    return self
  }
  let start = self.caveats.length()
  let mut signature = self.signature
  let caveats : ReadOnlyArray[Caveat] = ReadOnlyArray::makei(
    start + conditions.length(),
    i => {
      if i < start {
        self.caveats[i]
      } else {
        let c : Caveat = {
          identifier: conditions[i - start],
          location: None,
          vid: None,
        }
        signature = c.update(signature)
        c
      }
    },
  )
  { ..self, caveats, signature, }
}

///|
/// Issuing a third-party caveat needs host entropy or a caller-provided
/// 24-byte nonce, and a 32-byte signature on the current token.
#derive(Eq)
pub suberror SealError {
  EntropyUnavailable
  InvalidNonceLength
  InvalidSignatureLength
}

///|
/// Append a third-party caveat using a raw shared secret and a challenge ID.
/// Use host entropy by default. An explicit nonce must be 24 fresh CSPRNG bytes.
/// Never reuse a nonce under the same pre-caveat signature.
pub fn Macaroon::third_party(
  self : Macaroon,
  key~ : Bytes,
  identifier~ : Bytes,
  location? : Bytes,
  nonce? : Bytes,
) -> Macaroon raise SealError {
  let nonce = match nonce {
    Some(n) => n
    None => {
      guard @env.rand(24) is Some(n) else { raise EntropyUnavailable }
      n
    }
  }
  guard nonce.length() == 24 else { raise InvalidNonceLength }
  guard @crypto.seal(self.signature, nonce, @crypto.derive_key(key))
    is Some(vid) else {
    raise InvalidSignatureLength
  }
  append(self, { location, identifier, vid: Some(vid), })
}

///|
/// Bind each discharge, including nested ones, to the final root signature.
pub fn Macaroon::prepare_for_request(
  self : Macaroon,
  discharge : Macaroon,
) -> Macaroon {
  { ..discharge, signature: bind(self.signature, discharge.signature), }
}

///|
/// Bind a discharge signature to the final root signature (both 32 bytes).
/// Prefer prepare_for_request to bind a complete token exactly once.
pub fn bind(root : Bytes, discharge : Bytes) -> Bytes {
  @crypto.hash2(Bytes::make(32, 0), root, discharge)
}
