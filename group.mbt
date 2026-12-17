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
  for t in tables {
    if !sources.contains(t.url) {
      raise Invalid("找不到数据表 \{t.url}")
    }
  }
  let report = process_tables(tables, url => [sources[url]].iter(), e => {
    emit(e.triple)
  })
  if report.errors is [e, ..] {
    raise Invalid("\{e.file} 记录 \{e.record} 列 \{e.column}: \{e.message}")
  }
}
