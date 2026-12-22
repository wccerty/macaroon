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

///|
/// Nested tokens issued by pymacaroons 0.13.0. libmacaroons ca0211d8 verified
/// the three outcomes and reserialized v1 and v2. JSON comes from pymacaroons.
test "vault MFA and device proofs across 27 format triples bind to the final root" {
  let roots = python_triplet(
    "MDAxM2xvY2F0aW9uIHZhdWx0CjAwMTdpZGVudGlmaWVyIHZhdWx0LTcKMDAwZGNpZCByZWFkCjAwMGFjaWQgQQowMDUxdmlkIGDY8YPPz5v4HCDW2zDP4TPEJdBtIP9kri_oPuyAQwlzrcgPwGwQtXfsaAuvWzuDq8k7rp-wNUxgFtXbU4Rc6_L3fqKxGUd05AowMDBiY2wgbWZhCjAwMmZzaWduYXR1cmUgUQ0A6v2cHwh7zalhxqkB7zSrI7rN7MPXp1S0r2rkUGQK",
    "AgEFdmF1bHQCB3ZhdWx0LTcAAgRyZWFkAAEDbWZhAgFBBEhg2PGDz8-b-Bwg1tswz-EzxCXQbSD_ZK4v6D7sgEMJc63ID8BsELV37GgLr1s7g6vJO66fsDVMYBbV21OEXOvy936isRlHdOQAAAYgUQ0A6v2cHwh7zalhxqkB7zSrI7rN7MPXp1S0r2rkUGQ",
    "{\"i\": \"vault-7\", \"s64\": \"UQ0A6v2cHwh7zalhxqkB7zSrI7rN7MPXp1S0r2rkUGQ\", \"l\": \"vault\", \"c\": [{\"i\": \"read\"}, {\"i\": \"A\", \"v64\": \"YNjxg8_Pm_gcINbbMM_hM8Ql0G0g_2SuL-g-7IBDCXOtyA_AbBC1d-xoC69bO4OryTuun7A1TGAW1dtThFzr8vd-orEZR3Tk\", \"l\": \"mfa\"}]}",
  )
  let mfa = python_triplet(
    "MDAxMWxvY2F0aW9uIG1mYQowMDExaWRlbnRpZmllciBBCjAwMGFjaWQgQgowMDUxdmlkIKKWZ6YHfF7dfD44SFbcyeFaK3u5sLM4lp-5oIBHp8hC5zLJFC-_bDDLRFjLH-qYid9JZZA_Z6Lc2X96uaYLYjMP92nL1HuNdgowMDBlY2wgZGV2aWNlCjAwMmZzaWduYXR1cmUgr4Tak4NeTQExWShlcWgkSEbqFPdLi9SQCPlotGohiisK",
    "AgEDbWZhAgFBAAEGZGV2aWNlAgFCBEiilmemB3xe3Xw-OEhW3MnhWit7ubCzOJafuaCAR6fIQucyyRQvv2wwy0RYyx_qmInfSWWQP2ei3Nl_ermmC2IzD_dpy9R7jXYAAAYgr4Tak4NeTQExWShlcWgkSEbqFPdLi9SQCPlotGohiis",
    "{\"i\": \"A\", \"s64\": \"r4Tak4NeTQExWShlcWgkSEbqFPdLi9SQCPlotGohiis\", \"l\": \"mfa\", \"c\": [{\"i\": \"B\", \"v64\": \"opZnpgd8Xt18PjhIVtzJ4Vore7mwsziWn7mggEenyELnMskUL79sMMtEWMsf6piJ30llkD9notzZf3q5pgtiMw_3acvUe412\", \"l\": \"device\"}]}",
  )
  let device = python_triplet(
    "MDAxNGxvY2F0aW9uIGRldmljZQowMDExaWRlbnRpZmllciBCCjAwMTVjaWQgc2Vzc2lvbiA9IDQyCjAwMmZzaWduYXR1cmUgebuyuz13dpAQaPC9D8HEZ6Q2SSR3SXUf1Re5a6LHhEIK",
    "AgEGZGV2aWNlAgFCAAIMc2Vzc2lvbiA9IDQyAAAGIHm7srs9d3aQEGjwvQ_BxGekNkkkd0l1H9UXuWuix4RC",
    "{\"i\": \"B\", \"s64\": \"ebuyuz13dpAQaPC9D8HEZ6Q2SSR3SXUf1Re5a6LHhEI\", \"l\": \"device\", \"c\": [{\"i\": \"session = 42\"}]}",
  )
  let unbound = python_triplet(
    "MDAxNGxvY2F0aW9uIGRldmljZQowMDExaWRlbnRpZmllciBCCjAwMTVjaWQgc2Vzc2lvbiA9IDQyCjAwMmZzaWduYXR1cmUgPY7l6VoilKyGm7FMbHvNt8a28rMgwiSxbeUDJEBF_3EK",
    "AgEGZGV2aWNlAgFCAAIMc2Vzc2lvbiA9IDQyAAAGID2O5elaIpSshpuxTGx7zbfGtvKzIMIksW3lAyRARf9x",
    "{\"i\": \"B\", \"s64\": \"PY7l6VoilKyGm7FMbHvNt8a28rMgwiSxbeUDJEBF_3E\", \"l\": \"device\", \"c\": [{\"i\": \"session = 42\"}]}",
  )
  let intermediate = python_triplet(
    "MDAxNGxvY2F0aW9uIGRldmljZQowMDExaWRlbnRpZmllciBCCjAwMTVjaWQgc2Vzc2lvbiA9IDQyCjAwMmZzaWduYXR1cmUguP_XQ7SnyytfKBxreO7fgvkLWPsXE7JQppM_RBVbxj8K",
    "AgEGZGV2aWNlAgFCAAIMc2Vzc2lvbiA9IDQyAAAGILj_10O0p8srXygca3ju34L5C1j7FxOyUKaTP0QVW8Y_",
    "{\"i\": \"B\", \"s64\": \"uP_XQ7SnyytfKBxreO7fgvkLWPsXE7JQppM_RBVbxj8\", \"l\": \"device\", \"c\": [{\"i\": \"session = 42\"}]}",
  )
  let key = b"root-secret"
  let facts = [b"read", b"session = 42"]
  for root in roots {
    for first in mfa {
      for last in device {
        @verifier.verify(root, key~, exact=facts, discharges=[first, last])
        @verifier.verify(root, key~, exact=facts, discharges=[last, first])
        assert_true(
          try {
            @verifier.verify(root, key~, exact=[b"read", b"session = 43"], discharges=[
              first, last,
            ])
            false
          } catch {
            Unsatisfied(0) => true
            _ => false
          },
        )
      }
      for invalid in [..unbound, ..intermediate] {
        assert_true(
          try {
            @verifier.verify(root, key~, exact=facts, discharges=[
              first, invalid,
            ])
            false
          } catch {
            BadBinding => true
            _ => false
          },
        )
      }
    }
  }
}
