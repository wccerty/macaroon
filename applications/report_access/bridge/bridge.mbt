///|
#export_name("createService")
pub fn create_service(key : String, data : String) -> @access.Service? {
  Some(@access.Service::new(@access.read_key(key), data)) catch {
    _ => None
  }
}

///|
#export_name("handle")
pub fn handle(
  service : @access.Service,
  verb : String,
  path : String,
  admin : Bool,
  token : String,
  ttl : String,
  reads : String,
  fresh_id : String,
  now : Int64,
) -> String {
  ToJson::to_json(
    service.handle({ verb, path, admin, token, ttl, reads, fresh_id, now, }),
  ).stringify()
}
