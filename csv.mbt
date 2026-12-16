///|
pub(all) suberror CsvwError {
  Invalid(String)
}

///|
/// 逐字符读取，保留引号中的换行。
pub fn parse_csv(
  input : String,
  delimiter~ : Char = ',',
) -> Array[Array[String]] raise CsvwError {
  let rows = []
  let mut row = []
  let mut field = StringBuilder()
  let mut quoted = false
  let mut closed = false
  let mut cr = false
  let mut start = true
  for c in input {
    if start {
      start = false
      if c == '\u{feff}' {
        continue
      }
    }
    if cr {
      cr = false
      if c == '\n' {
        continue
      }
    }
    if quoted {
      if c == '"' {
        quoted = false
        closed = true
      } else {
        field.write_char(c)
      }
    } else if c == delimiter || c == '\n' || c == '\r' {
      row.push(field.to_string())
      field = StringBuilder()
      closed = false
      if c != delimiter {
        rows.push(row)
        row = []
        cr = c == '\r'
      }
    } else if c == '"' && (closed || field.to_string() == "") {
      if closed {
        field.write_char('"')
      }
      closed = false
      quoted = true
    } else if closed || c == '"' {
      raise Invalid("第 \{rows.length()+1} 条记录的引号不合法")
    } else {
      field.write_char(c)
    }
  }
  if quoted {
    raise Invalid("第 \{rows.length()+1} 条记录的引号未闭合")
  }
  if closed || row.length() > 0 || field.to_string() != "" {
    row.push(field.to_string())
    rows.push(row)
  }
  rows
}
