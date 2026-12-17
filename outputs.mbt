///|
/// 每条边写成独立节点，便于分块组成合法的 JSON-LD 数组。
pub fn json_node(t : Triple) -> Json raise CsvwError {
  let term = t.object_term
  let value : Json = if term.has_prefix("<") && term.has_suffix(">") {
    Json::object({ "@id": Json::string(term[1:term.length() - 1].to_owned()) })
  } else {
    guard term.rev_split_once("\"") is Some((head, suffix)) else {
      raise Invalid("无效 RDF 字面量")
    }
    let v = @json.parse(head.to_owned() + "\"") catch {
      _ => raise Invalid("无效转义")
    }
    let suffix = suffix.to_owned()
    if suffix.has_prefix("@") {
      Json::object({
        "@value": v,
        "@language": Json::string(suffix[1:].to_owned()),
      })
    } else if suffix.has_prefix("^^<") && suffix.has_suffix(">") {
      Json::object({
        "@value": v,
        "@type": Json::string(suffix[3:suffix.length() - 1].to_owned()),
      })
    } else if suffix == "" {
      Json::object({ "@value": v })
    } else {
      raise Invalid("无效 RDF 后缀")
    }
  }
  let node = Map([("@id", Json::string(t.subject))])
  node[t.predicate] = Json::array([value])
  Json::object(node)
}

///|
pub fn jsonld(graph : Array[Triple]) -> Json raise CsvwError {
  Json::array(graph.map(json_node))
}

///|
pub fn trace(e : Evidence) -> Json {
  Json::object({
    "file": Json::string(e.file),
    "record": ToJson::to_json(e.record),
    "line": ToJson::to_json(e.line),
    "column": Json::string(e.column),
    "raw": match e.raw {
      Some(v) => Json::string(v)
      None => Json::null()
    },
    "term": Json::string(e.triple.object_term),
    "rule": e.rule,
    "triple": Json::string(ntriples([e.triple])),
  })
}

///|
/// 输入为同一种规范化序列化器生成的语句，比较集合而非记录次数。
pub fn difference(before : Iter[String], after : Iter[String]) -> Json {
  let a = Map([])
  let b = Map([])
  for line in before {
    if line != "" {
      a[line] = true
    }
  }
  for line in after {
    if line != "" {
      b[line] = true
    }
  }
  let added = []
  let removed = []
  for line, _ in a {
    if !b.contains(line) {
      removed.push(Json::string(line))
    }
  }
  for line, _ in b {
    if !a.contains(line) {
      added.push(Json::string(line))
    }
  }
  Json::object({ "add": Json::array(added), "delete": Json::array(removed) })
}
