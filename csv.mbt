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
  scan_csv(
    [input].iter(),
    (_, _, fields) => {
      rows.push(fields)
      true
    },
    delimiter~,
  )
  rows
}

///|
/// 返回 false 可中止读取。行号与记录号从一开始，跨块保留引号状态。
pub fn scan_csv(
  chunks : Iter[String],
  accept : (Int32, Int32, Array[String]) -> Bool,
  location~ : (Int32, Int32, Int32) -> Unit = (_, _, _) => (),
  delimiter~ : Char = ',',
) -> Unit raise CsvwError {
  let mut line = 1
  let mut origin = 1
  let mut number = 1
  let mut prev_cr = false
  let mut row = []
  let mut field = StringBuilder()
  let mut quoted = false
  let mut closed = false
  let mut cr = false
  let mut start = true
  for input in chunks {
    for c in input {
      if c == '\r' || (c == '\n' && !prev_cr) {
        line += 1
      }
      prev_cr = c == '\r'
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
          if !accept(number, origin, row) {
            return
          }
          number += 1
          origin = line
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
        location(number, line, row.length() + 1)
        raise Invalid(
          "第 \{number} 条记录（物理行 \{line}，列 \{row.length()+1}）的引号不合法",
        )
      } else {
        field.write_char(c)
      }
    }
  }
  if quoted {
    location(number, line, row.length() + 1)
    raise Invalid(
      "第 \{number} 条记录（物理行 \{line}，列 \{row.length()+1}）的引号未闭合",
    )
  }
  if closed || row.length() > 0 || field.to_string() != "" {
    row.push(field.to_string())
    ignore(accept(number, origin, row))
  }
}
