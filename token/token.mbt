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
pub fn Macaroon::restrict(self : Macaroon, condition : Bytes) -> Macaroon {
  append(self, { identifier: condition, location: None, vid: None, })
}

///|
#derive(Eq)
pub suberror SealError {
  EntropyUnavailable
  InvalidNonceLength
  InvalidSignatureLength
}

///|
/// Use host entropy by default. An explicit nonce must be 24 fresh CSPRNG bytes.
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
pub fn bind(root : Bytes, discharge : Bytes) -> Bytes {
  @crypto.hash2(Bytes::make(32, 0), root, discharge)
}
