///|
#derive(ToJson)
pub struct Issue {
  file : String
  record : Int32
  line : Int32
  column : String
  rule : String
  message : String
}

///|
#derive(ToJson)
pub struct Report {
  errors : Array[Issue]
  triples : Int32
  stopped : Bool
}

///|
pub struct Evidence {
  triple : Triple
  file : String
  record : Int32
  line : Int32
  column : String
  raw : String?
  rule : Json
}

///|
/// 第三个参数为零表示只查找，否则在不存在时写入首条记录号。
pub fn memory_index() -> (String, String, Int32) -> Int32 {
  let data : Map[String, Map[String, Int32]] = Map([])
  (url, key, n) => {
    if !data.contains(url) {
      data[url] = Map([])
    }
    let first = data[url].get(key).unwrap_or(0)
    if n != 0 && first == 0 {
      data[url][key] = n
    }
    first
  }
}

///|
/// 每次打开数据源须返回同一快照。输出在校验报告成功后方可提交。
pub fn process_tables(
  tables : Array[Table],
  open_source : (String) -> Iter[String],
  emit : (Evidence) -> Unit,
  index~ : (String, String, Int32) -> Int32 = memory_index(),
  limit~ : Int32 = 1,
  parse_type~ : (Column, String) -> String raise CsvwError = builtin_parser,
  rule~ : (Column, String) -> Unit raise CsvwError = no_rule,
) -> Report {
  let errors = []
  let cap = if limit < 1 { 1 } else { limit }
  let mut triples = 0
  for pass in [1, 2] {
    for t in tables {
      if errors.length() >= cap {
        break
      }
      let cols = t.columns.filter(c => !c.virtual_col)
      let names = cols.map(c => c.name)
      let mut number = 0
      let mut physical = 1
      let mut fault = ""
      let report = (id : String, col : String, msg : String) => {
        if errors.length() < cap {
          errors.push(Issue::{
            file: t.url,
            record: number,
            line: physical,
            column: col,
            rule: id,
            message: msg,
          })
        }
      }
      scan_csv(
        open_source(t.url),
        (n, line, fields) => {
          number = n
          physical = line
          if n == 1 && t.header {
            if fields != names {
              if pass == 1 {
                report("header", "", "表头应为 \{names.join(",")}")
              }
              return false
            }
            return true
          }
          if fields.length() != cols.length() {
            if pass == 1 {
              report("width", "", "列数不符")
            }
            return errors.length() < cap
          }
          let row = Map([])
          for i, c in cols {
            let v = fields[i]
            if !c.nulls.contains(v) {
              row[c.name] = v
            } else if pass == 1 && (c.required || t.primary.contains(c.name)) {
              report("required", c.name, "不得为空")
            }
          }
          if pass == 1 {
            if key_value(row, t.primary) is Some(k) {
              let prior = index(t.url, k, n)
              if prior != 0 {
                report(
                  "primaryKey",
                  t.primary.join(","),
                  "主键 \{k} 与记录 \{prior} 重复",
                )
              }
            }
          } else {
            for fk in t.foreign {
              if key_value(row, fk.column) is Some(k) &&
                index(fk.resource, k, 0) == 0 {
                report(
                  "foreignKey",
                  fk.column.join(","),
                  "\{fk.resource} 找不到键 \{k}",
                )
              }
            }
            row["_row"] = (if t.header { n - 1 } else { n }).to_string()
            for i, c in t.columns {
              if errors.length() >= cap {
                break
              }
              let mut id = "template"
              map_cell(c, row, parse_type, rule, k => id = k, triple => {
                triples += 1
                emit(Evidence::{
                  triple,
                  file: t.url,
                  record: n,
                  line,
                  column: c.name,
                  raw: if c.virtual_col {
                    None
                  } else {
                    Some(fields[i])
                  },
                  rule: c.effective,
                })
              }) catch {
                Invalid(e) => report(id, c.name, e)
              }
            }
          }
          errors.length() < cap
        },
        location=(rec, ln, col) => {
          number = rec
          physical = ln
          fault = col.to_string()
        },
        delimiter=t.delimiter,
      ) catch {
        Invalid(e) => if pass == 1 { report("csv", fault, e) }
      }
      if pass == 1 && number == 0 && errors.is_empty() {
        report("empty", "", "缺少记录")
      }
    }
  }
  { errors, triples, stopped: errors.length() >= cap, }
}

///|
pub fn builtin_parser(c : Column, item : String) -> String raise CsvwError {
  literal(item, datatype=c.datatype, lang=c.lang)
}

///|
fn no_rule(_c : Column, _v : String) -> Unit raise CsvwError {
  if _c.name == "" {
    raise Invalid("空列名")
  }
}

///|
pub extend Issue with ToJson::{to_json}

///|
pub extend Report with ToJson::{to_json}
