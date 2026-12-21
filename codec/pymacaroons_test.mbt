// Generated with pymacaroons 0.13.0. V2 binary is stored in its unpadded
// Base64url transport envelope. The JSON strings are the unmodified v2 output.

///|
let root_v1 = "MDAxM2xvY2F0aW9uIGZpbGVzCjAwMTdpZGVudGlmaWVyIHJvb3QtMTkKMDAwZGNpZCByZWFkCjAwMTJjaWQgY2hhbGxlbmdlCjAwNTF2aWQgMVS5I3_2I7b7pCzGn-NRJzeoM_7rmf-nvjb0-wYQKG6s8QNcSj7u2rp5gs5N4Ju7V7RFoehEXcBDBx6DpvpyDZslB0Jx592yCjAwMGNjbCBhdXRoCjAwMmZzaWduYXR1cmUgs3Fw6MuY406m1twwdHQtA-jz0aVh0KK7A8BD_gjSC6kK"

///|
let root_v2 = "AgEFZmlsZXMCB3Jvb3QtMTkAAgRyZWFkAAEEYXV0aAIJY2hhbGxlbmdlBEgxVLkjf_YjtvukLMaf41EnN6gz_uuZ_6e-NvT7BhAobqzxA1xKPu7aunmCzk3gm7tXtEWh6ERdwEMHHoOm-nINmyUHQnHn3bIAAAYgs3Fw6MuY406m1twwdHQtA-jz0aVh0KK7A8BD_gjSC6k"

///|
let root_json = "{\"i\": \"root-19\", \"s64\": \"s3Fw6MuY406m1twwdHQtA-jz0aVh0KK7A8BD_gjSC6k\", \"l\": \"files\", \"c\": [{\"i\": \"read\"}, {\"i\": \"challenge\", \"v64\": \"MVS5I3_2I7b7pCzGn-NRJzeoM_7rmf-nvjb0-wYQKG6s8QNcSj7u2rp5gs5N4Ju7V7RFoehEXcBDBx6DpvpyDZslB0Jx592y\", \"l\": \"auth\"}]}"

///|
let plain_v1 = "MDAxMmxvY2F0aW9uIGF1dGgKMDAxOWlkZW50aWZpZXIgY2hhbGxlbmdlCjAwMGVjaWQgZnJlc2gKMDAyZnNpZ25hdHVyZSDRENf-RnqRb2BRrm7AMrcSaNH30NmwtK4JGiuJQ20lGQo"

///|
let plain_v2 = "AgEEYXV0aAIJY2hhbGxlbmdlAAIFZnJlc2gAAAYg0RDX_kZ6kW9gUa5uwDK3EmjR99DZsLSuCRoriUNtJRk"

///|
let plain_json = "{\"i\": \"challenge\", \"s64\": \"0RDX_kZ6kW9gUa5uwDK3EmjR99DZsLSuCRoriUNtJRk\", \"l\": \"auth\", \"c\": [{\"i\": \"fresh\"}]}"

///|
let bound_v1 = "MDAxMmxvY2F0aW9uIGF1dGgKMDAxOWlkZW50aWZpZXIgY2hhbGxlbmdlCjAwMGVjaWQgZnJlc2gKMDAyZnNpZ25hdHVyZSDi-nQfeTBZ-tI8WLMI5FnzhWgrOeIxjEdstTt7H5WuTAo"

///|
let bound_v2 = "AgEEYXV0aAIJY2hhbGxlbmdlAAIFZnJlc2gAAAYg4vp0H3kwWfrSPFizCORZ84VoKzniMYxHbLU7ex-Vrkw"

///|
let bound_json = "{\"i\": \"challenge\", \"s64\": \"4vp0H3kwWfrSPFizCORZ84VoKzniMYxHbLU7ex-Vrkw\", \"l\": \"auth\", \"c\": [{\"i\": \"fresh\"}]}"

///|
let wrong_v1 = "MDAxMmxvY2F0aW9uIGF1dGgKMDAxOWlkZW50aWZpZXIgY2hhbGxlbmdlCjAwMGVjaWQgZnJlc2gKMDAyZnNpZ25hdHVyZSB12UmwOJvVnWNmW1hH4Gg4xtSFwvp2jjJVkajYhhmhqQo"

///|
let wrong_v2 = "AgEEYXV0aAIJY2hhbGxlbmdlAAIFZnJlc2gAAAYgddlJsDib1Z1jZltYR-BoOMbUhcL6do4yVZGo2IYZoak"

///|
let wrong_json = "{\"i\": \"challenge\", \"s64\": \"ddlJsDib1Z1jZltYR-BoOMbUhcL6do4yVZGo2IYZoak\", \"l\": \"auth\", \"c\": [{\"i\": \"fresh\"}]}"

///|
let empty_v1 = "MDAxM2xvY2F0aW9uIGVtcHR5CjAwMWFpZGVudGlmaWVyIG5vLWNhdmVhdHMKMDAyZnNpZ25hdHVyZSASDSpChoFVzYp72MDZ6wXZmtlCfJ--oOg_dlG0PZmVogo"

///|
let empty_v2 = "AgEFZW1wdHkCCm5vLWNhdmVhdHMAAAYgEg0qQoaBVc2Ke9jA2esF2ZrZQnyfvqDoP3ZRtD2ZlaI"

///|
let empty_json = "{\"i\": \"no-caveats\", \"s64\": \"Eg0qQoaBVc2Ke9jA2esF2ZrZQnyfvqDoP3ZRtD2ZlaI\", \"l\": \"empty\"}"

///|
fn python_triplet(
  v1 : String,
  v2 : String,
  json : String,
) -> Array[@token.Macaroon] raise {
  let binary = @base64.decode(v2, url_safe=true)
  let m = @codec.decode_v1(v1)
  assert_eq(@codec.encode_v1(m), v1)
  assert_true(@codec.encode_v2(m) == binary)
  assert_true(invalid_json(json))
  let decoded = [
    m,
    @codec.decode_v2(binary),
    @codec.decode_json(json, pymacaroons=true),
  ]
  for token in decoded {
    assert_true(token == m)
    assert_true(@codec.decode_json(@codec.encode_json(token)) == m)
  }
  decoded
}

///|
test "pymacaroons 0.13.0 third-party grant and discharges across all wire pairs" {
  let roots = python_triplet(root_v1, root_v2, root_json)
  let plain = python_triplet(plain_v1, plain_v2, plain_json)
  let bound = python_triplet(bound_v1, bound_v2, bound_json)
  let key = b"root-secret"
  let facts = [b"read", b"fresh"]
  let shared = b"shared-secret"
  let cid = b"challenge"
  guard roots[0].caveats[1].vid is Some(vid) else { fail("missing VID") }
  let issued = @token.issue(key~, location=b"files", identifier=b"root-19")
    .restrict(b"read")
    .third_party(
      location=b"auth",
      key=shared,
      identifier=cid,
      nonce=vid[:24].to_owned(),
    )
  let d = @token.issue(key=shared, location=b"auth", identifier=cid).restrict(
    b"fresh",
  )
  assert_true(issued == roots[0])
  assert_true(d == plain[0])
  assert_true(issued.prepare_for_request(d) == bound[0])
  let wrong = python_triplet(wrong_v1, wrong_v2, wrong_json)
  assert_true(issued.restrict(b"read").prepare_for_request(d) == wrong[0])
  for root in roots {
    for proof in bound {
      @verifier.verify(root, key~, exact=facts, discharges=[proof])
    }
    for proof in [..plain, ..wrong] {
      assert_true(
        try {
          @verifier.verify(root, key~, exact=facts, discharges=[proof])
          false
        } catch {
          BadBinding => true
          _ => false
        },
      )
    }
  }
}

///|
test "pymacaroons 0.13.0 root without caveats omits v and c" {
  for m in python_triplet(empty_v1, empty_v2, empty_json) {
    assert_true(m.caveats.is_empty())
    @verifier.verify(m, key=b"root-secret", expected_identifier=b"no-caveats")
  }
}
