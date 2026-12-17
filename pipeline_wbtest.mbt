///|
test "循环引用与前向引用使用完整索引" {
  let tables = metadata(
    (
      #|{"url":"r","tableSchema":{"primaryKey":"id","columns":[{"name":"id"},{"name":"ref"}],"foreignKeys":[{"columnReference":"ref","reference":{"resource":"r","columnReference":"id"}}]}}
    ),
  )
  assert_eq(validate(tables, { "r": "id,ref\nA,B\nB,A" }), 4)
}

///|
test "多行字段后的诊断位置、精确范围和错误上限" {
  let tables = metadata(
    (
      #|{"url":"r","tableSchema":{"columns":[{"name":"text"},{"name":"price","datatype":{"base":"decimal","maxInclusive":"12345678901234567890.01"}}]}}
    ),
  )
  let report = process_tables(
    tables,
    _ => {
      ["text,price\n\"x\n", "y\",1\nz,12345678901234567890.02\nz,x\nz,3"].iter()
    },
    _ => (),
    limit=2,
  )
  assert_eq(report.errors.length(), 2)
  assert_eq(report.errors[0].line, 4)
  assert_eq(report.errors[0].record, 3)
  assert_eq(report.errors[0].rule, "maxInclusive")
  assert_eq(report.errors[1].rule, "datatype")
  assert_true(report.stopped)
}

///|
test "继承、类型扩展和规则回调" {
  let tables = metadata(
    (
      #|{"required":true,"tables":[{"url":"r","lang":"zh","tableSchema":{"columns":[{"name":"code","lang":"en"}]}}]}
    ),
  )
  let c = tables[0].columns[0]
  assert_eq(c.origins["required"], "group")
  assert_eq(c.origins["lang"], "column")
  let graph = []
  let report = process_tables(
    tables,
    _ => ["code\nOK\nbad"].iter(),
    e => graph.push(e.triple),
    parse_type=(col, v) => builtin_parser(col, "id-" + v),
    rule=(_, v) => if v == "bad" { raise Invalid("禁用编号") },
  )
  assert_eq(report.errors.length(), 1)
  assert_eq(graph[0].object_term, "\"id-OK\"@en")
}

///|
test "共享来源消失一次不删除关系" {
  let change = difference(["A", "A", "B"].iter(), ["A", "C"].iter())
  assert_true(get(change, "delete") == Some(Json::array([Json::string("B")])))
  let graph = convert_table(
    metadata(
      (
        #|{"tableSchema":{"columns":[{"name":"n","datatype":"integer"}]}}
      ),
    )[0],
    "n\n42",
  )
  assert_true(jsonld(graph).stringify().contains("#integer"))
}
