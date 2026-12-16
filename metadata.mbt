///|
pub struct Column {
  name : String
  property : String?
  link : String?
  datatype : String
  required : Bool
  nulls : Array[String]
  lang : String?
  suppress : Bool
}

///|
pub struct ForeignKey {
  column : String
  resource : String
  target : String
}

///|
fn foreign_keys(s : Json) -> Array[ForeignKey] raise CsvwError {
  match get(s, "foreignKeys") {
    None => []
    Some(Array(keys)) =>
      keys.map(k => {
        guard attr(k, "columnReference") is Some(column) &&
          get(k, "reference") is Some(r) &&
          attr(r, "resource") is Some(resource) &&
          attr(r, "columnReference") is Some(target) else {
          raise Invalid("仅支持单列外键")
        }
        ForeignKey::{ column, resource, target, }
      })
    _ => raise Invalid("foreignKeys 应为数组")
  }
}

///|
pub struct Table {
  foreign : Array[ForeignKey]
  url : String
  about : String
  columns : Array[Column]
  delimiter : Char
  primary : String?
}

///|
fn attr(j : Json, key : String) -> String? raise CsvwError {
  match get(j, key) {
    None => None
    Some(String(v)) => Some(v)
    _ => raise Invalid("\{key} 应为字符串")
  }
}

///|
fn flag(j : Json, key : String) -> Bool raise CsvwError {
  match get(j, key) {
    None => false
    Some(True) => true
    Some(False) => false
    _ => raise Invalid("\{key} 应为布尔值")
  }
}

///|
fn table(j : Json) -> Table raise CsvwError {
  guard get(j, "tableSchema") is Some(s) else {
    raise Invalid("缺少 tableSchema")
  }
  guard get(s, "columns") is Some(Array(cols)) && cols.length() > 0 else {
    raise Invalid("缺少列定义")
  }
  let columns = []
  let seen = Map([])
  for c in cols {
    guard attr(c, "name") is Some(name) && name != "" else {
      raise Invalid("列名为空")
    }
    if seen.contains(name) {
      raise Invalid("重复列 \{name}")
    }
    seen[name] = true
    let nulls = match get(c, "null") {
      None => [""]
      Some(String(v)) => [v]
      Some(Array(a)) =>
        a.map(x => {
          guard x is String(v) else {
            raise Invalid("null 应为字符串数组")
          }
          v
        })
      _ => raise Invalid("非法 null 标记")
    }
    columns.push(Column::{
      name,
      property: attr(c, "propertyUrl"),
      link: attr(c, "valueUrl"),
      datatype: attr(c, "datatype").unwrap_or("string"),
      required: flag(c, "required"),
      nulls,
      lang: attr(c, "lang"),
      suppress: flag(c, "suppressOutput"),
    })
  }
  let dialect = get(j, "dialect").unwrap_or(Json::empty_object())
  let d = attr(dialect, "delimiter").unwrap_or(",")
  guard d.to_array() is [delimiter] && !"\r\n\"".contains_char(delimiter) else {
    raise Invalid("非法分隔符")
  }
  let primary = attr(s, "primaryKey")
  if primary is Some(k) && !seen.contains(k) {
    raise Invalid("未知主键 \{k}")
  }
  guard attr(s, "aboutUrl") is Some(about) else {
    raise Invalid("请在 tableSchema 指定 aboutUrl")
  }
  {
    foreign: foreign_keys(s),
    url: attr(j, "url").unwrap_or(""),
    about,
    columns,
    delimiter,
    primary,
  }
}

///|
pub fn metadata(source : String) -> Array[Table] raise CsvwError {
  let j = @json.parse(source, reject_duplicate_keys=true) catch {
    e => raise Invalid("JSON: \{e}")
  }
  match get(j, "tables") {
    None => [table(j)]
    Some(Array(a)) if a.length() > 0 => a.map(table)
    _ => raise Invalid("tables 应为非空数组")
  }
}

///|
fn get(j : Json, key : String) -> Json? {
  if j is Object(m) {
    m.get(key)
  } else {
    None
  }
}
