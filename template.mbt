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
  render_iri(compile_iri(template), values)
}

///|
/// 在编译期拆分常量与变量，热路径无需重新扫描模板。
pub enum Segment {
  Fixed(String)
  Variable(String)
}

///|
fn compile_iri(template : String) -> Array[Segment] raise CsvwError {
  let parts = []
  let mut out = StringBuilder()
  let mut inside = false
  for c in template {
    if c == '{' && !inside {
      parts.push(Fixed(out.to_string()))
      out = StringBuilder()
      inside = true
    } else if c == '}' && inside {
      let name = out.to_string()
      if name == "" {
        raise Invalid("空模板变量")
      }
      parts.push(Variable(name))
      out = StringBuilder()
      inside = false
    } else if c == '{' || c == '}' {
      raise Invalid("模板括号不匹配")
    } else if !inside && (c.to_int() <= 32 || "<>\"\\^|\u{60}".contains_char(c)) {
      raise Invalid("IRI 包含非法字符")
    } else {
      out.write_char(c)
    }
  }
  if inside ||
    !(template.has_prefix("https://") ||
    template.has_prefix("http://") ||
    template.has_prefix("urn:")) {
    raise Invalid("模板未闭合或不是绝对 IRI: \{template}")
  }
  parts.push(Fixed(out.to_string()))
  parts
}

///|
fn render_iri(
  parts : Array[Segment],
  values : Map[String, String],
) -> String raise CsvwError {
  if parts is [Fixed(text)] {
    return text
  }
  let out = StringBuilder()
  for p in parts {
    match p {
      Fixed(text) => out.write_string(text)
      Variable(name) => {
        guard values.get(name) is Some(v) && v != "" else {
          raise Invalid("模板变量缺失或为空: \{name}")
        }
        out.write_string(encode_component(v))
      }
    }
  }
  out.to_string()
}
