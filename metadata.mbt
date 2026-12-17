///|
pub struct Column {
  subject_plan : Array[Segment]
  predicate_plan : Array[Segment]
  object_plan : Array[Segment]?
  name : String
  property : String?
  link : String?
  effective : Json
  origins : Map[String, String]
  rules : Json
  datatype : String
  required : Bool
  nulls : Array[String]
  lang : String?
  virtual_col : Bool
  separator : String?
  suppress : Bool
}

///|
pub struct ForeignKey {
  column : Array[String]
  resource : String
  target : Array[String]
}

///|
fn key_columns(j : Json, key : String) -> Array[String] raise CsvwError {
  let names = match get(j, key) {
    Some(String(v)) => [v]
    Some(Array(a)) =>
      a.map(x => {
        guard x is String(v) else { raise Invalid("\{key} 需要列名") }
        v
      })
    _ => raise Invalid("\{key} 需要列名或非空列名数组")
  }
  if names.is_empty() {
    raise Invalid("\{key} 不得为空数组")
  }
  let seen = Map([])
  for name in names {
    if name == "" || seen.contains(name) {
      raise Invalid("\{key} 列名为空或重复")
    }
    if name == "_row" {
      raise Invalid("_row 为保留变量")
    }
    seen[name] = true
  }
  names
}

///|
fn foreign_keys(s : Json) -> Array[ForeignKey] raise CsvwError {
  match get(s, "foreignKeys") {
    None => []
    Some(Array(keys)) =>
      keys.map(k => {
        guard get(k, "reference") is Some(r) &&
          attr(r, "resource") is Some(resource) else {
          raise Invalid("外键缺少引用表")
        }
        let column = key_columns(k, "columnReference")
        let target = key_columns(r, "columnReference")
        if column.length() != target.length() {
          raise Invalid("外键两侧列数不同")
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
  header : Bool
  delimiter : Char
  primary : Array[String]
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
fn table(j : Json, group : Json) -> Table raise CsvwError {
  guard get(j, "tableSchema") is Some(s) else {
    raise Invalid("缺少 tableSchema")
  }
  guard get(s, "columns") is Some(Array(cols)) && cols.length() > 0 else {
    raise Invalid("缺少列定义")
  }
  let columns = []
  let seen = Map([])
  let url = attr(j, "url").unwrap_or("")
  let base = "urn:csvw:" + encode_component(url) + ":"
  for raw in cols {
    guard raw is Object(obj) else { raise Invalid("列应为对象") }
    let effective = obj.copy()
    let origins = Map([])
    for key, _ in obj {
      origins[key] = "column"
    }
    for (label, level) in [("schema", s), ("table", j), ("group", group)] {
      for
        key in [
          "datatype", "lang", "null", "required", "separator", "propertyUrl", "valueUrl",
          "aboutUrl",
        ] {
        if !effective.contains(key) && get(level, key) is Some(v) {
          effective[key] = v
          origins[key] = label
        }
      }
    }
    let c = Json::object(effective)

    guard attr(c, "name") is Some(name) && name != "" else {
      raise Invalid("列名为空")
    }
    if seen.contains(name) {
      raise Invalid("重复列 \{name}")
    }
    if name == "_row" {
      raise Invalid("_row 为保留变量")
    }
    seen[name] = true
    for
      (k, v) in [
        ("propertyUrl", Json::string(base + encode_component(name))),
        ("aboutUrl", Json::string(base + "row:{_row}")),
        ("datatype", Json::string("string")),
        ("required", Json::boolean(false)),
        ("null", Json::string("")),
      ] {
      if !effective.contains(k) {
        effective[k] = v
        origins[k] = "default"
      }
    }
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
    let rules = match get(c, "datatype") {
      Some(Object(_) as o) => o
      _ => Json::empty_object()
    }
    let link = attr(c, "valueUrl")
    columns.push(Column::{
      subject_plan: compile_iri(attr(c, "aboutUrl").unwrap()),
      predicate_plan: compile_iri(attr(c, "propertyUrl").unwrap()),
      object_plan: match link {
        Some(u) => Some(compile_iri(u))
        None => None
      },
      name,
      property: attr(c, "propertyUrl"),
      link,
      rules,
      effective: c,
      origins,
      datatype: if get(c, "datatype") is Some(Object(_)) {
        attr(rules, "base").unwrap_or("string")
      } else {
        attr(c, "datatype").unwrap_or("string")
      },
      required: flag(c, "required"),
      nulls,
      lang: attr(c, "lang"),
      virtual_col: flag(c, "virtual"),
      separator: attr(c, "separator"),
      suppress: flag(c, "suppressOutput"),
    })
  }
  let dialect = get(j, "dialect").unwrap_or(
    get(group, "dialect").unwrap_or(Json::empty_object()),
  )
  let d = attr(dialect, "delimiter").unwrap_or(",")
  guard d.to_array() is [delimiter] && !"\r\n\"".contains_char(delimiter) else {
    raise Invalid("非法分隔符")
  }
  let primary = if get(s, "primaryKey") is None {
    []
  } else {
    key_columns(s, "primaryKey")
  }
  for k in primary {
    if !seen.contains(k) {
      raise Invalid("未知主键 \{k}")
    }
  }
  let about = attr(s, "aboutUrl").unwrap_or(
    attr(j, "aboutUrl").unwrap_or(
      attr(group, "aboutUrl").unwrap_or(base + "row:{_row}"),
    ),
  )
  let result = Table::{
    foreign: foreign_keys(s),
    url: attr(j, "url").unwrap_or(""),
    about,
    columns,
    header: get(dialect, "header") != Some(Json::boolean(false)),
    delimiter,
    primary,
  }
  check_schema(result)
  result
}

///|
pub fn metadata(source : String) -> Array[Table] raise CsvwError {
  let j = @json.parse(
    source,
    reject_duplicate_keys=true,
    preserve_number_repr=true,
  ) catch {
    e => raise Invalid("JSON: \{e}")
  }
  let tables = match get(j, "tables") {
    None => [table(j, Json::empty_object())]
    Some(Array(a)) if a.length() > 0 => a.map(item => table(item, j))
    _ => raise Invalid("tables 应为非空数组")
  }
  let by_name = Map([])
  for t in tables {
    if by_name.contains(t.url) {
      raise Invalid("重复表名 \{t.url}")
    }
    by_name[t.url] = t.primary
  }
  for t in tables {
    for fk in t.foreign {
      if by_name.get(fk.resource) != Some(fk.target) ||
        !fk.column.iter().all(k => t.columns.iter().any(c => c.name == k)) {
        raise Invalid("\{t.url} 外键列或引用主键无效")
      }
    }
  }
  tables
}

///|
pub fn explain(tables : Array[Table]) -> Json {
  Json::array(
    tables.map(t => {
      Json::object({
        "url": Json::string(t.url),
        "columns": Json::array(
          t.columns.map(c => {
            Json::object({
              "rules": c.effective,
              "origins": Json::object(c.origins.map((_, v) => Json::string(v))),
            })
          }),
        ),
      })
    }),
  )
}

///|
fn get(j : Json, key : String) -> Json? {
  if j is Object(m) {
    m.get(key)
  } else {
    None
  }
}
