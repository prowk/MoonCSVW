///|
fn dot_quote(value : String) -> String {
  Json::string(value).stringify(escape_slash=false)
}

///|
/// 共享实体用同一个节点，字面量使用独立方框。
pub fn dot(graph : Array[Triple]) -> String {
  let out = StringBuilder()
  out.write_string("digraph CSVW {\n  rankdir=LR;\n")
  for i, t in graph {
    let source = dot_quote("<" + t.subject + ">")
    let target = if t.object_term.has_prefix("<") {
      dot_quote(t.object_term)
    } else {
      let node = "v\{i}"
      out.write_string(
        "  \{node} [shape=box,label=\{dot_quote(t.object_term)}];\n",
      )
      node
    }
    out.write_string(
      "  \{source} -> \{target} [label=\{dot_quote(t.predicate)}];\n",
    )
  }
  out.write_string("}\n")
  out.to_string()
}
