///|
#derive(FromJson)
priv struct Invoice {
  report : String
  invoice : String
  cents : String
}

///|
priv struct Summary {
  invoices : Int32
  total : Int32
}

///|
// Validate the entire catalog at startup. Never silently drop duplicate invoices
// or use floating-point amounts. Bounds keep each sum within an Int32.
fn summarize(data : String) -> Map[String, Summary] raise AccessError {
  guard data.length() <= 1048576 else { raise BadInput }
  let rows : Array[Invoice] = @json.from_json(
    @json.parse(data, reject_duplicate_keys=true),
  ) catch {
    _ => raise BadInput
  }
  guard rows.length() > 0 && rows.length() <= 10000 else { raise BadInput }
  let seen : Map[String, Unit] = Map([])
  let reports : Map[String, Summary] = Map([])
  for row in rows {
    ignore(count(row.report, 999999))
    guard !row.invoice.is_empty() &&
      row.invoice.length() <= 64 &&
      !seen.contains(row.invoice) else {
      raise BadInput
    }
    seen[row.invoice] = ()
    let amount = count(row.cents, 100000)
    let current = reports.get_or_default(row.report, { invoices: 0, total: 0, })
    reports[row.report] = {
      invoices: current.invoices + 1,
      total: current.total + amount,
    }
  }
  reports
}
