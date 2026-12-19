///|
/// Base64 is the outer fixture envelope described in doc/tests.txt.
fn unwrap(s : String) -> Bytes raise {
  @base64.decode(s, url_safe=true)
}

///|
test "caveat_v1_1.vtest authorized" {
  let m = @codec.decode_v1(
    @utf8.decode(
      unwrap(
        "TURBeU1XeHZZMkYwYVc5dUlHaDBkSEE2THk5bGVHRnRjR3hsTG05eVp5OEtNREF4Tldsa1pXNTBhV1pwWlhJZ2EyVjVhV1FLTURBeFpHTnBaQ0JoWTJOdmRXNTBJRDBnTXpjek5Ua3lPRFUxT1Fvd01ESm1jMmxuYm1GMGRYSmxJUFZJQl9iY2J0LUl2dzl6QnJPQ0pXS2pZbE05djNNNXVtRjJYYVM5SloySENn",
      ),
    ),
  )
  @verifier.verify(m, key=b"this is the key", exact=[b"account = 3735928559"])
}

///|
test "caveat_v1_2.vtest unauthorized" {
  let m = @codec.decode_v1(
    @utf8.decode(
      unwrap(
        "TURBeU1XeHZZMkYwYVc5dUlHaDBkSEE2THk5bGVHRnRjR3hsTG05eVp5OEtNREF4Tldsa1pXNTBhV1pwWlhJZ2EyVjVhV1FLTURBeFpHTnBaQ0JoWTJOdmRXNTBJRDBnTXpjek5Ua3lPRFUxT1Fvd01ESm1jMmxuYm1GMGRYSmxJUFZJQl9iY2J0LUl2dzl6QnJPQ0pXS2pZbE05djNNNXVtRjJYYVM5SloySENn",
      ),
    ),
  )
  assert_true(
    try {
      @verifier.verify(m, key=b"this is the key", exact=[
        b"account = 0000000000",
      ])
      false
    } catch {
      Unsatisfied(_) => true
      _ => false
    },
  )
}

///|
test "caveat_v1_3.vtest unauthorized" {
  let m = @codec.decode_v1(
    @utf8.decode(
      unwrap(
        "TURBeU1XeHZZMkYwYVc5dUlHaDBkSEE2THk5bGVHRnRjR3hsTG05eVp5OEtNREF4Tldsa1pXNTBhV1pwWlhJZ2EyVjVhV1FLTURBeFpHTnBaQ0JoWTJOdmRXNTBJRDBnTXpjek5Ua3lPRFUxT1Fvd01ESm1jMmxuYm1GMGRYSmxJUFZJQl9iY2J0LUl2dzl6QnJPQ0pXS2pZbE05djNNNXVtRjJYYVM5SloySENn",
      ),
    ),
  )
  assert_true(
    try {
      @verifier.verify(m, key=b"this is the key", exact=[])
      false
    } catch {
      Unsatisfied(_) => true
      _ => false
    },
  )
}

///|
test "caveat_v1_4.vtest authorized" {
  let m = @codec.decode_v1(
    @utf8.decode(
      unwrap(
        "TURBeU1XeHZZMkYwYVc5dUlHaDBkSEE2THk5bGVHRnRjR3hsTG05eVp5OEtNREF4Tldsa1pXNTBhV1pwWlhJZ2EyVjVhV1FLTURBeFpHTnBaQ0JoWTJOdmRXNTBJRDBnTXpjek5Ua3lPRFUxT1Fvd01ERTFZMmxrSUhWelpYSWdQU0JoYkdsalpRb3dNREptYzJsbmJtRjBkWEpsSUV2cFo4MGVvTWF5YTY5cVNwVHVtd1d4V0liYUM2aGVqRUtwUEkwT0VsNzhDZw==",
      ),
    ),
  )
  @verifier.verify(m, key=b"this is the key", exact=[
    b"account = 3735928559", b"user = alice",
  ])
}

///|
test "caveat_v1_5.vtest unauthorized" {
  let m = @codec.decode_v1(
    @utf8.decode(
      unwrap(
        "TURBeU1XeHZZMkYwYVc5dUlHaDBkSEE2THk5bGVHRnRjR3hsTG05eVp5OEtNREF4Tldsa1pXNTBhV1pwWlhJZ2EyVjVhV1FLTURBeFpHTnBaQ0JoWTJOdmRXNTBJRDBnTXpjek5Ua3lPRFUxT1Fvd01ERTFZMmxrSUhWelpYSWdQU0JoYkdsalpRb3dNREptYzJsbmJtRjBkWEpsSUV2cFo4MGVvTWF5YTY5cVNwVHVtd1d4V0liYUM2aGVqRUtwUEkwT0VsNzhDZw==",
      ),
    ),
  )
  assert_true(
    try {
      @verifier.verify(m, key=b"this is the key", exact=[
        b"account = 3735928559",
      ])
      false
    } catch {
      Unsatisfied(_) => true
      _ => false
    },
  )
}

///|
test "caveat_v1_6.vtest unauthorized" {
  let m = @codec.decode_v1(
    @utf8.decode(
      unwrap(
        "TURBeU1XeHZZMkYwYVc5dUlHaDBkSEE2THk5bGVHRnRjR3hsTG05eVp5OEtNREF4Tldsa1pXNTBhV1pwWlhJZ2EyVjVhV1FLTURBeFpHTnBaQ0JoWTJOdmRXNTBJRDBnTXpjek5Ua3lPRFUxT1Fvd01ERTFZMmxrSUhWelpYSWdQU0JoYkdsalpRb3dNREptYzJsbmJtRjBkWEpsSUV2cFo4MGVvTWF5YTY5cVNwVHVtd1d4V0liYUM2aGVqRUtwUEkwT0VsNzhDZw==",
      ),
    ),
  )
  assert_true(
    try {
      @verifier.verify(m, key=b"this is the key", exact=[b"user = alice"])
      false
    } catch {
      Unsatisfied(_) => true
      _ => false
    },
  )
}

///|
test "caveat_v2_1.vtest authorized" {
  let m = @codec.decode_v2(
    unwrap(
      "AgETaHR0cDovL2V4YW1wbGUub3JnLwIFa2V5aWQAAhRhY2NvdW50ID0gMzczNTkyODU1OQAABiD1SAf23G7fiL8PcwazgiVio2JTPb9zObphdl2kvSWdhw",
    ),
  )
  @verifier.verify(m, key=b"this is the key", exact=[b"account = 3735928559"])
}

///|
test "caveat_v2_2.vtest unauthorized" {
  let m = @codec.decode_v2(
    unwrap(
      "AgETaHR0cDovL2V4YW1wbGUub3JnLwIFa2V5aWQAAhRhY2NvdW50ID0gMzczNTkyODU1OQAABiD1SAf23G7fiL8PcwazgiVio2JTPb9zObphdl2kvSWdhw",
    ),
  )
  assert_true(
    try {
      @verifier.verify(m, key=b"this is the key", exact=[
        b"account = 0000000000",
      ])
      false
    } catch {
      Unsatisfied(_) => true
      _ => false
    },
  )
}

///|
test "caveat_v2_3.vtest unauthorized" {
  let m = @codec.decode_v2(
    unwrap(
      "AgETaHR0cDovL2V4YW1wbGUub3JnLwIFa2V5aWQAAhRhY2NvdW50ID0gMzczNTkyODU1OQAABiD1SAf23G7fiL8PcwazgiVio2JTPb9zObphdl2kvSWdhw",
    ),
  )
  assert_true(
    try {
      @verifier.verify(m, key=b"this is the key", exact=[])
      false
    } catch {
      Unsatisfied(_) => true
      _ => false
    },
  )
}

///|
test "caveat_v2_4.vtest authorized" {
  let m = @codec.decode_v2(
    unwrap(
      "AgETaHR0cDovL2V4YW1wbGUub3JnLwIFa2V5aWQAAhRhY2NvdW50ID0gMzczNTkyODU1OQACDHVzZXIgPSBhbGljZQAABiBL6WfNHqDGsmuvakqU7psFsViG2guoXoxCqTyNDhJe_A",
    ),
  )
  @verifier.verify(m, key=b"this is the key", exact=[
    b"account = 3735928559", b"user = alice",
  ])
}

///|
test "caveat_v2_5.vtest unauthorized" {
  let m = @codec.decode_v2(
    unwrap(
      "AgETaHR0cDovL2V4YW1wbGUub3JnLwIFa2V5aWQAAhRhY2NvdW50ID0gMzczNTkyODU1OQACDHVzZXIgPSBhbGljZQAABiBL6WfNHqDGsmuvakqU7psFsViG2guoXoxCqTyNDhJe_A",
    ),
  )
  assert_true(
    try {
      @verifier.verify(m, key=b"this is the key", exact=[
        b"account = 3735928559",
      ])
      false
    } catch {
      Unsatisfied(_) => true
      _ => false
    },
  )
}

///|
test "caveat_v2_6.vtest unauthorized" {
  let m = @codec.decode_v2(
    unwrap(
      "AgETaHR0cDovL2V4YW1wbGUub3JnLwIFa2V5aWQAAhRhY2NvdW50ID0gMzczNTkyODU1OQACDHVzZXIgPSBhbGljZQAABiBL6WfNHqDGsmuvakqU7psFsViG2guoXoxCqTyNDhJe_A",
    ),
  )
  assert_true(
    try {
      @verifier.verify(m, key=b"this is the key", exact=[b"user = alice"])
      false
    } catch {
      Unsatisfied(_) => true
      _ => false
    },
  )
}

///|
test "root_v1_1.vtest authorized" {
  let m = @codec.decode_v1(
    @utf8.decode(
      unwrap(
        "TURBeU1XeHZZMkYwYVc5dUlHaDBkSEE2THk5bGVHRnRjR3hsTG05eVp5OEtNREF4Tldsa1pXNTBhV1pwWlhJZ2EyVjVhV1FLTURBeVpuTnBaMjVoZEhWeVpTQjgzdWVTVVJ4Ynh2VW9TRmdGMy1teVRuaGVLT0twa3dINTF4SEdDZU9POXdv",
      ),
    ),
  )
  @verifier.verify(m, key=b"this is the key", exact=[])
}

///|
test "root_v1_2.vtest unauthorized" {
  let m = @codec.decode_v1(
    @utf8.decode(
      unwrap(
        "TURBeU1XeHZZMkYwYVc5dUlHaDBkSEE2THk5bGVHRnRjR3hsTG05eVp5OEtNREF4Tldsa1pXNTBhV1pwWlhJZ2EyVjVhV1FLTURBeVpuTnBaMjVoZEhWeVpTQjgzdWVTVVJ4Ynh2VW9TRmdGMy1teVRuaGVLT0twa3dINTF4SEdDZU9POXdv",
      ),
    ),
  )
  assert_true(
    try {
      @verifier.verify(m, key=b"this is not the key", exact=[])
      false
    } catch {
      BadSignature => true
      _ => false
    },
  )
}

///|
test "root_v2_1.vtest authorized" {
  let m = @codec.decode_v2(
    unwrap(
      "AgETaHR0cDovL2V4YW1wbGUub3JnLwIFa2V5aWQAAAYgfN7nklEcW8b1KEhYBd_psk54XijiqZMB-dcRxgnjjvc",
    ),
  )
  @verifier.verify(m, key=b"this is the key", exact=[])
}

///|
test "root_v2_2.vtest unauthorized" {
  let m = @codec.decode_v2(
    unwrap(
      "AgETaHR0cDovL2V4YW1wbGUub3JnLwIFa2V5aWQAAAYgfN7nklEcW8b1KEhYBd_psk54XijiqZMB-dcRxgnjjvc",
    ),
  )
  assert_true(
    try {
      @verifier.verify(m, key=b"this is not the key", exact=[])
      false
    } catch {
      BadSignature => true
      _ => false
    },
  )
}

///|
test "serialization_1 all fields and all nine wire paths" {
  let v1 = @utf8.decode(
    unwrap(
      "TURBeU1XeHZZMkYwYVc5dUlHaDBkSEE2THk5bGVHRnRjR3hsTG05eVp5OEtNREF4Tldsa1pXNTBhV1pwWlhJZ2EyVjVhV1FLTURBeVpuTnBaMjVoZEhWeVpTQjgzdWVTVVJ4Ynh2VW9TRmdGMy1teVRuaGVLT0twa3dINTF4SEdDZU9POXdv",
    ),
  )
  let v2 = unwrap(
    "AgETaHR0cDovL2V4YW1wbGUub3JnLwIFa2V5aWQAAAYgfN7nklEcW8b1KEhYBd_psk54XijiqZMB-dcRxgnjjvc=",
  )
  let json = @utf8.decode(
    unwrap(
      "eyJ2IjoyLCJsIjoiaHR0cDovL2V4YW1wbGUub3JnLyIsImkiOiJrZXlpZCIsImMiOltdLCJzNjQiOiJmTjdua2xFY1c4YjFLRWhZQmRfcHNrNTRYaWppcVpNQi1kY1J4Z25qanZjIn0=",
    ),
  )
  let m = @codec.decode_v1(v1)
  @verifier.verify(m, key=b"this is the key", exact=[
    b"account = 3735928559", b"user = alice",
  ])
  for value in [m, @codec.decode_v2(v2), @codec.decode_json(json)] {
    assert_true(value == m)
    assert_eq(@codec.encode_v1(value), v1)
    assert_true(@codec.encode_v2(value) == v2)
    assert_eq(@codec.encode_json(value), json)
  }
}

///|
test "serialization_2 all fields and all nine wire paths" {
  let v1 = @utf8.decode(
    unwrap(
      "TURBeU1XeHZZMkYwYVc5dUlHaDBkSEE2THk5bGVHRnRjR3hsTG05eVp5OEtNREF4Tldsa1pXNTBhV1pwWlhJZ2EyVjVhV1FLTURBeFpHTnBaQ0JoWTJOdmRXNTBJRDBnTXpjek5Ua3lPRFUxT1Fvd01ESm1jMmxuYm1GMGRYSmxJUFZJQl9iY2J0LUl2dzl6QnJPQ0pXS2pZbE05djNNNXVtRjJYYVM5SloySENn",
    ),
  )
  let v2 = unwrap(
    "AgETaHR0cDovL2V4YW1wbGUub3JnLwIFa2V5aWQAAhRhY2NvdW50ID0gMzczNTkyODU1OQAABiD1SAf23G7fiL8PcwazgiVio2JTPb9zObphdl2kvSWdhw==",
  )
  let json = @utf8.decode(
    unwrap(
      "eyJ2IjoyLCJsIjoiaHR0cDovL2V4YW1wbGUub3JnLyIsImkiOiJrZXlpZCIsImMiOlt7ImkiOiJhY2NvdW50ID0gMzczNTkyODU1OSJ9XSwiczY0IjoiOVVnSDl0eHUzNGlfRDNNR3M0SWxZcU5pVXoyX2N6bTZZWFpkcEwwbG5ZYyJ9",
    ),
  )
  let m = @codec.decode_v1(v1)
  @verifier.verify(m, key=b"this is the key", exact=[
    b"account = 3735928559", b"user = alice",
  ])
  for value in [m, @codec.decode_v2(v2), @codec.decode_json(json)] {
    assert_true(value == m)
    assert_eq(@codec.encode_v1(value), v1)
    assert_true(@codec.encode_v2(value) == v2)
    assert_eq(@codec.encode_json(value), json)
  }
}

///|
test "serialization_3 all fields and all nine wire paths" {
  let v1 = @utf8.decode(
    unwrap(
      "TURBeU1XeHZZMkYwYVc5dUlHaDBkSEE2THk5bGVHRnRjR3hsTG05eVp5OEtNREF4Tldsa1pXNTBhV1pwWlhJZ2EyVjVhV1FLTURBeFpHTnBaQ0JoWTJOdmRXNTBJRDBnTXpjek5Ua3lPRFUxT1Fvd01ERTFZMmxrSUhWelpYSWdQU0JoYkdsalpRb3dNREptYzJsbmJtRjBkWEpsSUV2cFo4MGVvTWF5YTY5cVNwVHVtd1d4V0liYUM2aGVqRUtwUEkwT0VsNzhDZw==",
    ),
  )
  let v2 = unwrap(
    "AgETaHR0cDovL2V4YW1wbGUub3JnLwIFa2V5aWQAAhRhY2NvdW50ID0gMzczNTkyODU1OQACDHVzZXIgPSBhbGljZQAABiBL6WfNHqDGsmuvakqU7psFsViG2guoXoxCqTyNDhJe_A==",
  )
  let json = @utf8.decode(
    unwrap(
      "eyJ2IjoyLCJsIjoiaHR0cDovL2V4YW1wbGUub3JnLyIsImkiOiJrZXlpZCIsImMiOlt7ImkiOiJhY2NvdW50ID0gMzczNTkyODU1OSJ9LHsiaSI6InVzZXIgPSBhbGljZSJ9XSwiczY0IjoiUy1sbnpSNmd4ckpycjJwS2xPNmJCYkZZaHRvTHFGNk1RcWs4alE0U1h2dyJ9",
    ),
  )
  let m = @codec.decode_v1(v1)
  @verifier.verify(m, key=b"this is the key", exact=[
    b"account = 3735928559", b"user = alice",
  ])
  for value in [m, @codec.decode_v2(v2), @codec.decode_json(json)] {
    assert_true(value == m)
    assert_eq(@codec.encode_v1(value), v1)
    assert_true(@codec.encode_v2(value) == v2)
    assert_eq(@codec.encode_json(value), json)
  }
}
