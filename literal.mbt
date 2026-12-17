///|
fn numeric(s : String, decimal : Bool) -> Bool {
  let mut digits = 0
  let mut dot = false
  let mut first = true
  for c in s {
    if c >= '0' && c <= '9' {
      digits += 1
    } else if decimal && c == '.' && !dot {
      dot = true
    } else if !(first && (c == '-' || c == '+')) {
      return false
    }
    first = false
  }
  digits > 0
}

///|
fn valid_lang(lang : String) -> Bool {
  let mut first = true
  for part in lang.split("-") {
    if part.length() == 0 {
      return false
    }
    for c in part {
      if !(('a' <= c && c <= 'z') ||
        ('A' <= c && c <= 'Z') ||
        (!first && '0' <= c && c <= '9')) {
        return false
      }
    }
    first = false
  }
  !first
}

///|
/// 返回转义后的 RDF 字面量，保留任意精度数值的原始文本。
pub fn literal(
  value : String,
  datatype~ : String = "string",
  lang~ : String? = None,
) -> String raise CsvwError {
  let quoted = Json::string(value).stringify(escape_slash=false)
  if lang is Some(tag) {
    if datatype != "string" || !valid_lang(tag) {
      raise Invalid("语言标签无效: \{tag}")
    }
    return quoted + "@" + tag
  }
  let ok = match datatype {
    "string" => return quoted
    "integer" => numeric(value, false)
    "decimal" => numeric(value, true)
    "date" => date_ok(value)
    "time" => time_ok(value)
    "dateTime" =>
      if value.split_once("T") is Some((d, t)) {
        date_ok(d.to_owned()) && time_ok(t.to_owned())
      } else {
        false
      }
    "boolean" => ["true", "false", "0", "1"].contains(value)
    _ => raise Invalid("不支持的数据类型 \{datatype}")
  }
  if !ok {
    raise Invalid("值 \{value} 不符合 \{datatype}")
  }
  quoted + "^^<http://www.w3.org/2001/XMLSchema#" + datatype + ">"
}
