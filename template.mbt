///|
fn encode_component(value : String) -> String {
  let out = StringBuilder()
  let hex = "0123456789ABCDEF".to_array()
  for b in @utf8.encode(value) {
    let n = b.to_int()
    if (n >= 48 && n <= 57) ||
      (n >= 65 && n <= 90) ||
      (n >= 97 && n <= 122) ||
      [45, 46, 95, 126].contains(n) {
      out.write_char(n.to_char().unwrap())
    } else {
      out.write_char('%')
      out.write_char(hex[n / 16])
      out.write_char(hex[n % 16])
    }
  }
  out.to_string()
}

///|
/// 只允许绝对标识符，避免不同工作目录产生不同的图。
pub fn expand(
  template : String,
  values : Map[String, String],
) -> String raise CsvwError {
  let out = StringBuilder()
  let mut key = StringBuilder()
  let mut inside = false
  for c in template {
    if c == '{' && !inside {
      inside = true
      key = StringBuilder()
    } else if c == '}' && inside {
      let name = key.to_string()
      guard values.get(name) is Some(v) && v != "" else {
        raise Invalid("模板变量缺失或为空: \{name}")
      }
      out.write_string(encode_component(v))
      inside = false
    } else if c == '{' || c == '}' {
      raise Invalid("模板括号不匹配")
    } else if inside {
      key.write_char(c)
    } else if c.to_int() <= 32 || "<>\"\\^|\u{60}".contains_char(c) {
      raise Invalid("IRI 包含非法字符")
    } else {
      out.write_char(c)
    }
  }
  let result = out.to_string()
  if inside ||
    !(result.has_prefix("https://") ||
    result.has_prefix("http://") ||
    result.has_prefix("urn:")) {
    raise Invalid("模板未闭合或不是绝对 IRI: \{template}")
  }
  result
}
