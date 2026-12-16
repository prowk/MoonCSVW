# MoonCSVW

使用 MoonBit 把 CSV 行映射为 RDF 实体、属性和关系。适合将部门目录、产品清单等关联表导入知识图谱。项目实现 [W3C CSVW 元数据](https://www.w3.org/TR/tabular-metadata/) 和 [CSV2RDF](https://www.w3.org/TR/csv2rdf/) 的常用子集，输出业务三元组。

## 运行示例

需要 MoonBit 和 Node.js 22.14 或更新版本。默认构建目标为 JS，无第三方运行时依赖。克隆仓库后即可运行示例。

```sh
git clone https://github.com/prowk/MoonCSVW.git
cd MoonCSVW
moon run cmd/mooncsvw -- examples/team/metadata.json check
moon run cmd/mooncsvw -- examples/team/metadata.json nt
moon run cmd/mooncsvw -- examples/team/metadata.json ttl
moon run cmd/mooncsvw -- examples/team/metadata.json dot
```

[示例元数据](examples/team/metadata.json) 将三名员工和两个部门关联起来。校验通过后应有 10 条三元组。两名员工指向同一个研发部，第二名员工的职级为 NA，因此省略该属性。

```nt
<https://example.org/person/1> <https://example.org/memberOf> <https://example.org/team/R%26D> .
<https://example.org/team/R%26D> <https://example.org/name> "研发部"@zh .
```

省略格式时输出 N-Triples。ttl 合并同一主体的属性。dot 输出可交给 Graphviz 渲染的有向图。check 完成相同的转换并只打印统计。错误写入标准错误。可临时将 people.csv 中第一条记录的 R&D 改为 QA，观察外键报错后恢复。

## 关联商品和库存

[商品目录示例](examples/catalog/metadata.json) 中，CN 和 JP 两条商品记录使用相同的 SKU。复合主键 `["country","sku"]` 区分两者，库存表按相同顺序引用这两列。运行下列命令会生成 14 条三元组。

```sh
moon run cmd/mooncsvw -- examples/catalog/metadata.json ttl
```

```turtle
<https://example.org/product/CN/P01>
  <https://schema.org/name> "便携键盘"@zh ;
  <https://schema.org/keywords> "无线", "轻薄" ;
  <http://www.w3.org/1999/02/22-rdf-syntax-ns#type> <https://schema.org/Product> .
```

- `separator` 将标签字段按指定字符串拆成多个字面量。空值标记也适用于拆分后的各项。多值列不能用作键、模板变量或链接列。
- `virtual: true` 允许在末尾声明不占用 CSV 字段的列。使用 `propertyUrl` 和 `valueUrl` 为每行生成一条关系，例如为商品标记 RDF 类型。

## 自定义映射

1. 为单表指定 url 和 tableSchema，多张表则放进 tables 数组。CLI 从元数据目录或其子目录读取本地 UTF-8 文件。默认分隔符为逗号，可在表的 dialect.delimiter 中指定单个字符。
2. 按 CSV 表头顺序填写 columns，每列的 name 必须与表头一致。示例中的 id 通过 suppressOutput 仅参与模板替换。primaryKey 检查唯一性，foreignKeys 检查引用是否存在，支持单列和复合键，按原始字符串逐项比较。引用端须匹配目标主键的列序，含空值的外键跳过检查。
3. tableSchema.aboutUrl 定义主体，列的 propertyUrl 定义谓词，valueUrl 定义指向另一实体的地址。外键只校验，生成链接需要显式提供 valueUrl。模板支持简单的 {列名} 替换，变量按 UTF-8 百分号编码。使用 http、https 或 urn 绝对地址。
4. 普通列生成字面量。datatype 支持 string、integer、decimal 和 boolean。字符串可带 lang。null 接受单个标记或数组，默认空字符串。required 拒绝空值。记录号从 1 开始并包含表头，字段内的换行不另计。

## 作为库调用

将模块根包导入为 @csvw，宿主负责读取文本。以下函数返回 Turtle 字符串：

```moonbit
fn render(spec : String, files : Map[String, String]) -> String raise @csvw.CsvwError {
  let tables = @csvw.metadata(spec)
  let graph = @csvw.convert(tables, files)
  @csvw.turtle(graph)
}
```

files 的键与各表 url 完全一致。单表也可调用 convert_table。检查项目和运行小型回归集使用 `moon check` 和 `moon test`。

只需校验时可调用 `@csvw.validate(tables, files)`，返回三元组数量。它与 `convert` 共用验证流程，保留输入行和主键索引，逐条统计输出。

### 从 0.1 升级

元数据中的单列键仍可使用字符串。MoonBit 接口中的 `Table.primary`、`ForeignKey.column` 和 `ForeignKey.target` 已改为字符串数组。无主键时 `Table.primary` 为空数组。

## 支持范围

转换在内存中完成，遇到第一处错误即停止。暂不覆盖远程上下文、相对 IRI 解析、完整 URI 模板和标准模式的行级溯源。未识别的元数据属性可能被忽略。尚未通过完整 W3C 一致性测试。

核心解析与映射使用 MoonBit 编写，命令行通过 Node.js 读取文件和处理标准流。采用 [Apache-2.0](LICENSE) 许可证。
