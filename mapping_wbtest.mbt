///|
test "无表头数据绑定保留原始编号并检查键冲突" {
  let t = metadata(
      (
        #|{"dialect":{"header":false,"delimiter":";"},"tableSchema":{"primaryKey":"key","columns":[{"name":"key"},{"name":"score","null":["NA"]}]}}
      ),
    )[0]
  let rows = bind_rows(t, "001;NA\n002;3")
  assert_eq(rows.length(), 2)
  assert_eq(rows[0]["key"], "001")
  assert_false(rows[0].contains("score"))
  for csv in ["", "001;NA\n001;4", ";NA", "001;2;3"] {
    let failed = try {
      ignore(bind_rows(t, csv))
      false
    } catch {
      Invalid(_) => true
    }
    assert_true(failed)
  }
}

///|
test "无效的表结构在打开数据源前被拒绝" {
  for
    spec in [
      (
        #|{"tableSchema":{"columns":[{"name":"x"},{"name":"x"}]}}
      ),
      (
        #|{"tableSchema":{"columns":[{"name":"x","valueUrl":"urn:{missing}"}]}}
      ),
      (
        #|{"tableSchema":{"columns":[{"name":"x","datatype":{"base":"decimal","minimum":"wrong"}}]}}
      ),
      (
        #|{"tableSchema":{"columns":[{"name":"x"}],"primaryKey":"absent"}}
      ),
      (
        #|{"tableSchema":{"columns":[{"name":"x"}],"foreignKeys":[{"columnReference":"x","reference":{"resource":"missing","columnReference":"x"}}]}}
      ),
      (
        #|{"tableSchema":{"columns":[{"name":"x","virtual":true}]}}
      ),
      (
        #|{"tableSchema":{"columns":[{"name":"x","separator":""}]}}
      ),
      (
        #|{"dialect":{"delimiter":"::"},"tableSchema":{"columns":[{"name":"x"}]}}
      ),
    ] {
    let failed = try {
      ignore(metadata(spec))
      false
    } catch {
      Invalid(_) => true
    }
    assert_true(failed)
  }
}

///|
test "日期时间的闰年、时区与边界" {
  for
    value in [
      "2000-02-29T00:00:00Z", "2024-01-01T23:59:59.999-14:00", "2025-01-31T10:11:12+08:00",
    ] {
    assert_true(literal(value, datatype="dateTime").contains("#dateTime"))
  }
  for
    value in [
      "1900-02-29T12:00:00", "2024-04-31T12:00:00", "2024-02-29T12:60:00", "2024-02-29T12:00:00+14:01",
      "2024-02-29T12:00:00.Z",
    ] {
    let bad = try {
      ignore(literal(value, datatype="dateTime"))
      false
    } catch {
      Invalid(_) => true
    }
    assert_true(bad)
  }
}

///|
test "格式、Unicode 长度、负数与排他边界" {
  let plan = metadata(
    (
      #|{"tableSchema":{"columns":[{"name":"id","datatype":{"base":"string","format":"?##","length":3}},{"name":"value","datatype":{"base":"decimal","minExclusive":"-1.25","maxExclusive":"0"}}]}}
    ),
  )
  let report = process_tables(
    plan,
    _ => ["id,value\n🌿12,-1.2499\nA1X,-1.25\nB3,-0.0"].iter(),
    _ => (),
    limit=8,
  )
  assert_true(
    report.errors.map(e => e.rule) ==
    ["format", "minExclusive", "length", "maxExclusive"],
  )
}

///|
test "同一实体的多语言文本、引用和类型化输出" {
  let plan = metadata(
    (
      #|{"tableSchema":{"aboutUrl":"urn:row:{id}","columns":[{"name":"id","suppressOutput":true},{"name":"name","propertyUrl":"urn:name","lang":"zh-CN"},{"name":"ref","propertyUrl":"urn:ref","valueUrl":"urn:row:{ref}"},{"name":"flag","datatype":"boolean","propertyUrl":"urn:flag"}]}}
    ),
  )
  let graph = convert_table(
    plan[0],
    "id,name,ref,flag\nA,甲,B,true\nA,乙,C,0",
  )
  assert_eq(graph.length(), 6)
  let ttl = turtle(graph)
  assert_true(ttl.contains("\"甲\"@zh-CN, \"乙\"@zh-CN"))
  assert_true(ttl.contains("<urn:row:B>, <urn:row:C>"))
  let viz = dot(graph)
  assert_true(viz.contains("\"<urn:row:A>\" -> \"<urn:row:B>\""))
  assert_true(viz.contains("shape=box"))
  let ld = jsonld(graph).stringify()
  assert_true(ld.contains("\"@language\":\"zh-CN\""))
  assert_true(ld.contains("\"@id\":\"urn:row:C\""))
  assert_true(ld.contains("#boolean"))
}

///|
test "推断无表头样本并解释默认规则" {
  let spec = infer("1;true;NA\n2;false;3")
  let plan = metadata(spec.stringify())
  assert_false(plan[0].header)
  assert_eq(plan[0].columns[1].datatype, "boolean")
  assert_eq(convert_table(plan[0], "1;true;NA\n2;false;3").length(), 5)
  assert_true(explain(plan).stringify().contains("default"))
}

///|
test "仅在最后一个来源消失时删除，新增语句不重复" {
  let change = difference(["A", "B", "B"].iter(), ["A", "C", "C"].iter())
  assert_true(get(change, "add") == Some(Json::array([Json::string("C")])))
  assert_true(get(change, "delete") == Some(Json::array([Json::string("B")])))
}

///|
test "小数部分按相同位数比较，末尾零不改变大小" {
  assert_true(decimal_cmp("1.2499", "1.25") < 0)
  assert_true(decimal_cmp("-1.2499", "-1.25") > 0)
  assert_eq(decimal_cmp("+001.200", "1.2"), 0)
  assert_true(decimal_cmp("0.009", "0.01") < 0)
}
