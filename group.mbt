///|
/// 先建立主键索引再验证外键，允许表按任意顺序出现。
pub fn convert(
  tables : Array[Table],
  sources : Map[String, String],
) -> Array[Triple] raise CsvwError {
  let indices : Map[String, Map[String, Bool]] = Map([])
  let primary = Map([])
  let datasets = []
  for t in tables {
    if indices.contains(t.url) {
      raise Invalid("重复表名 \{t.url}")
    }
    guard sources.get(t.url) is Some(csv) else {
      raise Invalid("找不到数据表 \{t.url}")
    }
    let rows = bind_rows(t, csv) catch {
      Invalid(e) => raise Invalid("\{t.url}: \{e}")
    }
    let keys = Map([])
    if !t.primary.is_empty() {
      primary[t.url] = t.primary
      for row in rows {
        if key_value(row, t.primary) is Some(key) {
          keys[key] = true
        }
      }
    }
    indices[t.url] = keys
    datasets.push(rows)
  }
  let result = []
  for i, t in tables {
    for fk in t.foreign {
      if primary.get(fk.resource) != Some(fk.target) ||
        !fk.column.iter().all(name => t.columns.map(c => c.name).contains(name)) {
        raise Invalid(
          "\{t.url} 外键定义无效: \{fk.column.join(",")} -> \{fk.resource}.\{fk.target.join(",")}",
        )
      }
      for n, row in datasets[i] {
        if key_value(row, fk.column) is Some(v) &&
          !indices[fk.resource].contains(v) {
          raise Invalid(
            "\{t.url} 记录 \{n+2} 列 \{fk.column.join(",")}: \{fk.resource} 找不到键 \{v}",
          )
        }
      }
    }
    let triples = map_rows(t, datasets[i]) catch {
      Invalid(e) => raise Invalid("\{t.url}: \{e}")
    }
    for triple in triples {
      result.push(triple)
    }
  }
  result
}
