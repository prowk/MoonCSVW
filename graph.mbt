///|
pub struct Triple {
  subject : String
  predicate : String
  object_term : String
}

///|
fn check_schema(t : Table) -> Unit raise CsvwError {
  for c in t.columns {
    if !c.suppress && c.property is None {
      raise Invalid("列 \{c.name} 缺少 propertyUrl")
    }
    if !["integer", "decimal", "boolean", "string"].contains(c.datatype) {
      raise Invalid("列 \{c.name} 的类型不受支持")
    }
  }
}

///|
pub fn convert_table(t : Table, csv : String) -> Array[Triple] raise CsvwError {
  convert([t], Map([(t.url, csv)]))
}

///|
fn map_rows(
  t : Table,
  rows : Array[Map[String, String]],
) -> Array[Triple] raise CsvwError {
  check_schema(t)
  let graph = []
  for i, row in rows {
    let subject = expand(t.about, row) catch {
      Invalid(e) => raise Invalid("记录 \{i+2} 主体: \{e}")
    }
    for c in t.columns {
      if row.get(c.name) is Some(v) {
        try {
          let term = literal(v, datatype=c.datatype, lang=c.lang)
          if !c.suppress && c.property is Some(prop) {
            let predicate = expand(prop, row)
            let object_term = match c.link {
              None => term
              Some(url) => "<" + expand(url, row) + ">"
            }
            graph.push(Triple::{ subject, predicate, object_term, })
          }
        } catch {
          Invalid(e) => raise Invalid("记录 \{i+2} 列 \{c.name}: \{e}")
        }
      }
    }
  }
  graph
}

///|
pub fn ntriples(graph : Array[Triple]) -> String {
  let out = StringBuilder()
  for t in graph {
    out.write_string("<\{t.subject}> <\{t.predicate}> \{t.object_term} .\n")
  }
  out.to_string()
}
