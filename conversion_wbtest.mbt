///|
test "保留引号、跨行文本和末尾空字段" {
  let data = parse_csv("a,b,c\r\n\"x\"\"y\",\"甲\n乙\",\r\n")
  assert_eq(data.length(), 2)
  assert_true(data[1] == ["x\"y", "甲\n乙", ""])
}

///|
test "模板编码和整数输出" {
  let spec = metadata(
    (
      #|{"tableSchema":{"aboutUrl":"urn:p:{id}","columns":[{"name":"id","suppressOutput":true},{"name":"n","datatype":"integer","propertyUrl":"urn:level"}]}}
    ),
  )
  let result = convert_table(spec[0], "id,n\n中/1,12")
  assert_eq(
    ntriples(result),
    "<urn:p:%E4%B8%AD%2F1> <urn:level> \"12\"^^<http://www.w3.org/2001/XMLSchema#integer> .\n",
  )
}

///|
test "拒绝悬空外键并报告源记录" {
  let tables = metadata(
    (
      #|{"tables":[{"url":"a","tableSchema":{"aboutUrl":"urn:a:{id}","columns":[{"name":"id","suppressOutput":true}],"foreignKeys":[{"columnReference":"id","reference":{"resource":"b","columnReference":"id"}}]}},{"url":"b","tableSchema":{"primaryKey":"id","aboutUrl":"urn:b:{id}","columns":[{"name":"id","suppressOutput":true}]}}]}
    ),
  )
  let message = try {
    ignore(convert(tables, { "a": "id\n2", "b": "id\n1" }))
    ""
  } catch {
    Invalid(e) => e
  }
  assert_true(message.contains("a 记录 2 列 id"))
}

///|
test "复合键分量中出现分隔符也能区分，跨表按完整组合引用" {
  let tables = metadata(
    (
      #|{"tables":[{"url":"a","tableSchema":{"aboutUrl":"urn:a:{x}:{y}","columns":[{"name":"x","suppressOutput":true},{"name":"y","suppressOutput":true}],"foreignKeys":[{"columnReference":["x","y"],"reference":{"resource":"b","columnReference":["x","y"]}}]}},{"url":"b","tableSchema":{"primaryKey":["x","y"],"aboutUrl":"urn:b:{x}:{y}","columns":[{"name":"x","suppressOutput":true},{"name":"y","suppressOutput":true}]}}]}
    ),
  )
  let b = "x,y\na|b,c\na,b|c"
  ignore(convert(tables, { "a": "x,y\na,b|c", "b": b }))
  let error = try {
    ignore(convert(tables, { "a": "x,y\na,c", "b": b }))
    ""
  } catch {
    Invalid(e) => e
  }
  assert_true(error.contains("找不到键"))
}

///|
test "多值字段跳过空项，虚拟列无需 CSV 表头" {
  let tables = metadata(
    (
      #|{"tableSchema":{"aboutUrl":"urn:p:{id}","columns":[{"name":"id","suppressOutput":true},{"name":"tags","propertyUrl":"urn:tag","separator":"|"},{"name":"kind","virtual":true,"propertyUrl":"urn:type","valueUrl":"urn:Product"}]}}
    ),
  )
  let graph = convert_table(tables[0], "id,tags\n1,甲||乙")
  assert_eq(graph.length(), 3)
  assert_eq(graph[1].object_term, "\"乙\"")
  assert_eq(graph[2].object_term, "<urn:Product>")
}
