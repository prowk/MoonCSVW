///|
fn digits(s : String, width : Int32) -> Int32 {
  if s.length() != width {
    return -1
  }
  let mut n = 0
  for c in s {
    if c < '0' || c > '9' {
      return -1
    }
    n = n * 10 + c.to_int() - 48
  }
  n
}

///|
fn date_ok(v : String) -> Bool {
  let a = v.split("-").map(x => x.to_owned()).collect()
  guard a is [y, m, d] else { return false }
  let year = digits(y, 4)
  let month = digits(m, 2)
  let day = digits(d, 2)
  if year <= 0 || month < 1 || month > 12 || day < 1 {
    return false
  }
  let leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
  day <=
  [31, if leap { 29 } else { 28 }, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month -
  1]
}

///|
fn time_ok(v : String) -> Bool {
  let mut body = v
  if v.strip_suffix("Z") is Some(s) {
    body = s.to_owned()
  } else {
    for sep in ["+", "-"] {
      if v.split_once(sep) is Some((t, z)) {
        guard z.to_owned().split(":").map(x => x.to_owned()).collect() is [h, m] else {
          return false
        }
        let a = digits(h, 2)
        let b = digits(m, 2)
        if a < 0 || a > 14 || b < 0 || b > 59 || (a == 14 && b != 0) {
          return false
        }
        body = t.to_owned()
        break
      }
    }
  }
  if body.split_once(".") is Some((t, f)) {
    if f.length() == 0 || !f.iter().all(c => c >= '0' && c <= '9') {
      return false
    }
    body = t.to_owned()
  }
  guard body.split(":").map(x => digits(x.to_owned(), 2)).collect() is [h, m, s] else {
    return false
  }
  h >= 0 && h < 24 && m >= 0 && m < 60 && s >= 0 && s < 60
}

///|
/// 十进制按符号、有效整数位数和小数位比较，避免二进制浮点舍入。
fn decimal_parts(v : String) -> (Int32, String, String) {
  let a = v.trim_start(chars="+-").to_owned()
  let (i, f) = match a.split_once(".") {
    Some((i, f)) =>
      (i.trim_start(chars="0").to_owned(), f.trim_end(chars="0").to_owned())
    None => (a.trim_start(chars="0").to_owned(), "")
  }
  (if v.has_prefix("-") && (i != "" || f != "") { -1 } else { 1 }, i, f)
}

///|
fn decimal_cmp(x : String, y : String) -> Int32 {
  let (a, b, c) = decimal_parts(x)
  let (d, e, f) = decimal_parts(y)
  if a != d {
    return a - d
  }
  if b.length() != e.length() {
    return a * (b.length() - e.length())
  }
  if b != e {
    return a * b.compare(e)
  }
  // 等宽后按位比较，避免较长的小数部分被判为较大。
  let width = if c.length() > f.length() { c.length() } else { f.length() }
  a * c.pad_end(width, '0').compare(f.pad_end(width, '0'))
}

///|
fn bound(j : Json, key : String) -> String? raise CsvwError {
  match get(j, key) {
    None => None
    Some(String(s)) => Some(s)
    Some(Number(_) as n) => Some(n.stringify())
    _ => raise Invalid("无效边界 \{key}")
  }
}

///|
fn constraints(
  c : Column,
  v : String,
  stage : (String) -> Unit,
) -> Unit raise CsvwError {
  let dt = c.rules
  if dt is Object(obj) && obj.is_empty() {
    return
  }
  let length = v.iter().count().to_string()
  for
    k in [
      "minLength", "maxLength", "length", "minInclusive", "maxInclusive", "minExclusive",
      "maxExclusive", "minimum", "maximum",
    ] {
    if bound(dt, k) is Some(b) {
      stage(k)
      let size = k.contains("ength")
      let value = if size { length } else { v }
      if !numeric(b, !size) || !numeric(value, true) {
        raise Invalid("无效数值约束 \{k}")
      }
      let n = decimal_cmp(value, b)
      let ok = match k {
        "length" => n == 0
        "minExclusive" => n > 0
        "maxExclusive" => n < 0
        _ => if k.has_prefix("min") { n >= 0 } else { n <= 0 }
      }
      if !ok {
        raise Invalid("违反 \{k}=\{b}")
      }
    }
  }
  if attr(dt, "format") is Some(mask) {
    stage("format")
    if mask == "yyyy-MM-dd" && date_ok(v) {
      return
    }
    let chars = v.to_array()
    if chars.length() != mask.iter().count() {
      raise Invalid("格式不匹配 \{mask}")
    }
    for i, ch in mask.to_array() {
      let x = chars[i]
      if !(ch == '?' ||
        (ch == '#' && x >= '0' && x <= '9') ||
        (ch != '#' && ch == x)) {
        raise Invalid("格式不匹配 \{mask}")
      }
    }
  }
}

///|
fn check_constraints(c : Column) -> Unit raise CsvwError {
  ignore(attr(c.rules, "format"))
  for
    k in [
      "minLength", "maxLength", "length", "minInclusive", "maxInclusive", "minExclusive",
      "maxExclusive", "minimum", "maximum",
    ] {
    if bound(c.rules, k) is Some(b) {
      let size = k.contains("ength")
      if (size && (b.has_prefix("-") || !numeric(b, false))) ||
        (
          !size &&
          (!["decimal", "integer"].contains(c.datatype) || !numeric(b, true))
        ) {
        raise Invalid("列 \{c.name} 约束 \{k} 的类型或边界无效")
      }
    }
  }
}
