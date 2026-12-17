///|
pub struct Triple {
  subject : String
  predicate : String
  object_term : String
}

///|
fn check_schema(t : Table) -> Unit raise CsvwError {
  let variables = Map([("_row", "1")])
  let mut virtual_started = false
  for c in t.columns {
    let key = t.primary.contains(c.name) ||
      t.foreign.iter().any(f => f.column.contains(c.name))
    if c.virtual_col {
      virtual_started = true
      if c.link is None || c.separator is Some(_) || key || c.required {
        raise Invalid(
          "虚拟列 \{c.name} 需要 valueUrl，不能设置键、必填或分隔符",
        )
      }
    } else {
      if virtual_started {
        raise Invalid("虚拟列必须放在所有实体列之后")
      }
      if c.separator is Some(sep) {
        if sep == "" || key || c.link is Some(_) {
          raise Invalid(
            "多值列 \{c.name} 需要非空分隔符，不能用于键或 valueUrl",
          )
        }
      } else {
        variables[c.name] = "x"
      }
    }
  }
  ignore(expand(t.about, variables))
  for c in t.columns {
    if attr(c.effective, "aboutUrl") is Some(a) {
      ignore(expand(a, variables))
    }
    if c.property is Some(p) {
      ignore(expand(p, variables))
    }
    if c.link is Some(u) {
      ignore(expand(u, variables))
    }
    if c.lang is Some(tag) && (!valid_lang(tag) || c.datatype != "string") {
      raise Invalid("列 \{c.name} 的语言标签无效")
    }
    if !c.suppress && c.property is None {
      raise Invalid("列 \{c.name} 缺少 propertyUrl")
    }
    if !["date", "time", "dateTime", "integer", "decimal", "boolean", "string"].contains(
        c.datatype,
      ) {
      raise Invalid("列 \{c.name} 的类型不受支持")
    }
  }
}

///|
pub fn convert_table(t : Table, csv : String) -> Array[Triple] raise CsvwError {
  convert([t], Map([(t.url, csv)]))
}

///|
fn map_cell(
  c : Column,
  row : Map[String, String],
  parse_type : (Column, String) -> String raise CsvwError,
  rule : (Column, String) -> Unit raise CsvwError,
  stage : (String) -> Unit,
  emit : (Triple) -> Unit,
) -> Unit raise CsvwError {
  if c.suppress && c.virtual_col {
    return
  }
  if !c.virtual_col && !row.contains(c.name) {
    return
  }
  let subject = expand(attr(c.effective, "aboutUrl").unwrap(), row)
  if c.virtual_col {
    if !c.suppress && c.property is Some(prop) && c.link is Some(url) {
      emit(Triple::{
        subject,
        predicate: expand(prop, row),
        object_term: "<" + expand(url, row) + ">",
      })
    }
  } else if row.get(c.name) is Some(v) {
    let values = match c.separator {
      None => [v]
      Some(sep) =>
        v
        .split(sep)
        .map(part => part.to_owned())
        .filter(part => !c.nulls.contains(part))
        .collect()
    }
    if c.required && values.is_empty() {
      stage("required")
      raise Invalid("缺少必填值")
    }
    for item in values {
      stage("datatype")
      let term = parse_type(c, item)
      constraints(c, item, stage)
      stage("custom")
      rule(c, item)
      stage("template")
      if !c.suppress && c.property is Some(prop) {
        let predicate = expand(prop, row)
        let object_term = match c.link {
          None => term
          Some(url) => "<" + expand(url, row) + ">"
        }
        emit(Triple::{ subject, predicate, object_term, })
      }
    }
  }
}

///|
pub fn ntriples(graph : Array[Triple]) -> String {
  let out = StringBuilder()
  for t in graph {
    out.write_string("<\{t.subject}> <\{t.predicate}> \{t.object_term} .\n")
  }
  out.to_string()
}
