///|
/// 第一条记录为表头，后续行按列名绑定。
pub fn bind_rows(
  schema : Table,
  source : String,
) -> Array[Map[String, String]] raise CsvwError {
  indexed_rows(schema, source).0
}

///|
fn indexed_rows(
  schema : Table,
  source : String,
) -> (Array[Map[String, String]], Map[String, Int32]) raise CsvwError {
  let data = parse_csv(source, delimiter=schema.delimiter)
  guard data.length() > 0 else { raise Invalid("缺少表头") }
  let physical = schema.columns.filter(c => !c.virtual_col)
  let names = physical.map(c => c.name)
  if schema.header && data[0] != names {
    raise Invalid("表头应为 \{names.join(",")}")
  }
  let keys = Map([])
  let rows = []
  for i = (if schema.header { 1 } else { 0 }); i < data.length(); i = i + 1 {
    let fields = data[i]
    if fields.length() != names.length() {
      raise Invalid("记录 \{i+1} 列数不符")
    }
    let row = Map([])
    for n, c in physical {
      let value = fields[n]
      if c.nulls.contains(value) {
        if c.required || schema.primary.contains(c.name) {
          raise Invalid("记录 \{i+1} 列 \{c.name} 不得为空")
        }
      } else {
        row[c.name] = value
      }
    }
    if key_value(row, schema.primary) is Some(key) {
      if keys.get(key) is Some(old) {
        raise Invalid("记录 \{i+1} 主键 \{key} 与记录 \{old} 重复")
      }
      keys[key] = i + 1
    }
    rows.push(row)
  }
  (rows, keys)
}

///|
/// 使用数组序列化保留分量边界，避免分隔符拼接造成误判。
fn key_value(row : Map[String, String], columns : Array[String]) -> String? {
  if columns.is_empty() {
    return None
  }
  let parts = []
  for name in columns {
    guard row.get(name) is Some(value) else { return None }
    parts.push(value)
  }
  Some(Json::array(parts.map(v => Json::string(v))).stringify())
}
