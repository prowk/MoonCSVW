///|
/// 仅根据样本推断，保留可能丢失信息的文本。
pub fn infer(
  sample : String,
  url~ : String = "data.csv",
) -> Json raise CsvwError {
  let mut best = 0
  let mut delimiter = ','
  let mut rows = []
  for d in [',', ';', '\t', '|'] {
    let data = parse_csv(sample, delimiter=d) catch { _ => continue }
    if data.length() > 0 &&
      data[0].length() > best &&
      data.iter().all(row => row.length() == data[0].length()) {
      rows = data
      best = data[0].length()
      delimiter = d
    }
  }
  if best == 0 {
    raise Invalid("样本为空或记录宽度不一致")
  }
  let names = Map([])
  let header = rows[0]
    .iter()
    .all(s => {
      if s == "" || numeric(s, true) || date_ok(s) || names.contains(s) {
        false
      } else {
        names[s] = true
        true
      }
    })
  let columns = []
  let warnings = []
  if !header {
    warnings.push("未检测到表头，请核对自动列名")
  }
  for i, title in rows[0] {
    let name = if header { title } else { "col\{i+1}" }
    let mut candidates = [
      "integer", "decimal", "boolean", "date", "dateTime", "time",
    ]
    let nulls = [""]
    let mut count = 0
    let mut review = false
    for n, row in rows {
      if header && n == 0 {
        continue
      }
      let v = row[i]
      if ["", "NA", "N/A", "NULL"].contains(v) {
        if !nulls.contains(v) {
          nulls.push(v)
        }
        continue
      }
      count += 1
      if (v.has_prefix("0") && v.length() > 1 && numeric(v, false)) ||
        v.contains("/") {
        review = true
      }
      candidates = candidates.filter(k => {
        try {
          ignore(literal(v, datatype=k))
          true
        } catch {
          _ => false
        }
      })
    }
    if review {
      warnings.push(
        "\{name} 可能为前导零编号或歧义日期，保留字符串，请确认",
      )
    }
    let kind = if review || count == 0 || candidates.is_empty() {
      "string"
    } else {
      candidates[0]
    }
    columns.push(
      Json::object({
        "name": Json::string(name),
        "datatype": Json::string(kind),
        "null": Json::array(nulls.map(x => Json::string(x))),
      }),
    )
  }
  Json::object({
    "@context": Json::string("http://www.w3.org/ns/csvw"),
    "url": Json::string(url),
    "dialect": Json::object({
      "delimiter": Json::string(delimiter.to_string()),
      "header": Json::boolean(header),
    }),
    "tableSchema": Json::object({ "columns": Json::array(columns) }),
    "csvw:review": Json::array(warnings.map(x => Json::string(x))),
  })
}
