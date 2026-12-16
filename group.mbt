///|
/// 先建立主键索引再验证外键，允许表按任意顺序出现。
pub fn convert(
  tables : Array[Table],
  sources : Map[String, String],
) -> Array[Triple] raise CsvwError {
  let result = []
  visit(tables, sources, t => result.push(t))
  result
}

///|
/// 逐条校验并统计三元组，不保存输出图。
pub fn validate(
  tables : Array[Table],
  sources : Map[String, String],
) -> Int32 raise CsvwError {
  let mut count = 0
  visit(tables, sources, _ => count += 1)
  count
}

///|
fn visit(
  tables : Array[Table],
  sources : Map[String, String],
  emit : (Triple) -> Unit,
) -> Unit raise CsvwError {
  let indices = Map([])
  let primary = Map([])
  let datasets = []
  for t in tables {
    if indices.contains(t.url) {
      raise Invalid("重复表名 \{t.url}")
    }
    guard sources.get(t.url) is Some(csv) else {
      raise Invalid("找不到数据表 \{t.url}")
    }
    let (rows, keys) = indexed_rows(t, csv) catch {
      Invalid(e) => raise Invalid("\{t.url}: \{e}")
    }
    if !t.primary.is_empty() {
      primary[t.url] = t.primary
    }
    indices[t.url] = keys
    datasets.push(rows)
  }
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
    map_rows(t, datasets[i], emit) catch {
      Invalid(e) => raise Invalid("\{t.url}: \{e}")
    }
  }
}
