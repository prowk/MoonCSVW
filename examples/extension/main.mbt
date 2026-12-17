///|
/// 以分块内存源演示自定义类型解析、规则、索引和输出器。
fn main {
  try {
    let plan = @csvw.metadata(
      (
        #|{"url":"items","tableSchema":{"primaryKey":"id","aboutUrl":"urn:item:{id}","columns":[{"name":"id","suppressOutput":true},{"name":"code","propertyUrl":"urn:code"}]}}
      ),
    )
    let buffer = []
    let keys = Map([])
    let report = @csvw.process_tables(
      plan,
      _ => ["id,co", "de\n1,A12\n2,B43"].iter(),
      event => buffer.push(@csvw.trace(event)),
      index=(file, key, record) => {
        let id = (file, key)
        let prior = keys.get(id).unwrap_or(0)
        if record != 0 && prior == 0 {
          keys[id] = record
        }
        prior
      },
      parse_type=(column, value) => {
        if column.name == "code" {
          @csvw.literal("SKU-" + value)
        } else {
          @csvw.builtin_parser(column, value)
        }
      },
      rule=(column, value) => {
        if column.name == "code" && value.length() != 3 {
          raise @csvw.Invalid("编码应为三位")
        }
      },
    )
    if report.errors.is_empty() {
      println(Json::array(buffer).stringify())
    } else {
      println(report.to_json().stringify())
    }
  } catch {
    @csvw.Invalid(e) => println(e)
  }
}
