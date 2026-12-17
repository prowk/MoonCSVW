// 来源 https://github.com/w3c/csvw/tree/gh-pages/tests ，W3C 三条款 BSD 许可，见 THIRD_PARTY.md。

///|
test "W3C CSVW test231 主键" {
  let t = metadata(
      "{\n  \"@context\": \"http://www.w3.org/ns/csvw\",\n  \"rdfs:comment\": \"As defined in [tabular-data-model], validators must check that each row has a unique combination of values of cells in the indicated columns.\",\n  \"rdfs:label\": \"single column primaryKey success\",\n  \"url\": \"test231.csv\",\n  \"tableSchema\": {\n    \"columns\": [{\"name\": \"PK\", \"titles\": \"PK\"}],\n    \"primaryKey\": \"PK\"\n  }\n}",
    )[0]
  let ok = try {
    ignore(convert_table(t, "PK\n1\n2\n"))
    true
  } catch {
    Invalid(e) => if e.contains("重复") { false } else { raise Invalid(e) }
  }
  assert_eq(ok, true)
}

// 来源 https://github.com/w3c/csvw/tree/gh-pages/tests ，W3C 三条款 BSD 许可，见 THIRD_PARTY.md。

///|
test "W3C CSVW test232 主键" {
  let t = metadata(
      "{\n  \"@context\": \"http://www.w3.org/ns/csvw\",\n  \"rdfs:comment\": \"Validators MUST raise errors if there is more than one row with the same primary key.\",\n  \"rdfs:label\": \"single column primaryKey violation\",\n  \"url\": \"test232.csv\",\n  \"tableSchema\": {\n    \"columns\": [{\"name\": \"PK\", \"titles\": \"PK\"}],\n    \"primaryKey\": \"PK\"\n  }\n}",
    )[0]
  let ok = try {
    ignore(convert_table(t, "PK\n1\n1\n"))
    true
  } catch {
    Invalid(e) => if e.contains("重复") { false } else { raise Invalid(e) }
  }
  assert_eq(ok, false)
}

// 来源 https://github.com/w3c/csvw/tree/gh-pages/tests ，W3C 三条款 BSD 许可，见 THIRD_PARTY.md。

///|
test "W3C CSVW test233 主键" {
  let t = metadata(
      "{\n  \"@context\": \"http://www.w3.org/ns/csvw\",\n  \"rdfs:comment\": \"As defined in [tabular-data-model], validators must check that each row has a unique combination of values of cells in the indicated columns.\",\n  \"rdfs:label\": \"multiple column primaryKey success\",\n  \"url\": \"test233.csv\",\n  \"tableSchema\": {\n    \"columns\": [\n      {\"name\": \"PK1\", \"titles\": \"PK1\"},\n      {\"name\": \"PK2\", \"titles\": \"PK2\"}\n    ],\n    \"primaryKey\": [\"PK1\", \"PK2\"]\n  }\n}",
    )[0]
  let ok = try {
    ignore(convert_table(t, "PK1,PK2\nfoo,bar\nfoo,baz\nbaz,bar\n"))
    true
  } catch {
    Invalid(e) => if e.contains("重复") { false } else { raise Invalid(e) }
  }
  assert_eq(ok, true)
}

// 来源 https://github.com/w3c/csvw/tree/gh-pages/tests ，W3C 三条款 BSD 许可，见 THIRD_PARTY.md。

///|
test "W3C CSVW test234 主键" {
  let t = metadata(
      "{\n  \"@context\": \"http://www.w3.org/ns/csvw\",\n  \"rdfs:comment\": \"Validators MUST raise errors if there is more than one row with the same primary key.\",\n  \"rdfs:label\": \"multiple column primaryKey violation\",\n  \"url\": \"test234.csv\",\n  \"tableSchema\": {\n    \"columns\": [\n      {\"name\": \"PK1\", \"titles\": \"PK1\"},\n      {\"name\": \"PK2\", \"titles\": \"PK2\"}\n    ],\n    \"primaryKey\": [\"PK1\", \"PK2\"]\n  }\n}",
    )[0]
  let ok = try {
    ignore(convert_table(t, "PK1,PK2\nfoo,bar\nfoo,bar\n"))
    true
  } catch {
    Invalid(e) => if e.contains("重复") { false } else { raise Invalid(e) }
  }
  assert_eq(ok, false)
}

///|
test "块边界与高精度约束" {
  let lines = []
  scan_csv(["a,b\r", "\n\"你\n好\"", "\"x\",2\nz,1"].iter(), (_, line, _) => {
    lines.push(line)
    true
  })
  assert_true(lines == [1, 2, 4])
  assert_true(date_ok("2024-02-29") && !date_ok("2023-02-29"))
  assert_true(
    decimal_cmp("12345678901234567890.00001", "12345678901234567890.00002") < 0,
  )
  let draft = infer("id;day\n001;03/04/05")
  let t = metadata(draft.stringify())[0]
  assert_eq(t.columns[0].datatype, "string")
  assert_eq(t.columns[1].datatype, "string")
}
