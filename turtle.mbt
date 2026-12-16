///|
/// 依首次出现的顺序分组，同一主体仅输出一次。
pub fn turtle(graph : Array[Triple]) -> String {
  let groups : Map[String, Map[String, Array[String]]] = Map([])
  for t in graph {
    if !groups.contains(t.subject) {
      groups[t.subject] = Map([])
    }
    let props = groups[t.subject]
    if !props.contains(t.predicate) {
      props[t.predicate] = []
    }
    props[t.predicate].push(t.object_term)
  }
  let out = StringBuilder()
  for subject, props in groups {
    out.write_string("<\{subject}>\n")
    let lines = []
    for predicate, objects in props {
      lines.push("  <" + predicate + "> " + objects.join(", "))
    }
    out.write_string(lines.join(" ;\n"))
    out.write_string(" .\n")
  }
  out.to_string()
}
