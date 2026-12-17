# MoonCSVW 使用指南

## 命令行

`moon run cmd/mooncsvw -- <文件> <操作> [参数]`。批量运行时可以直接调用 `node _build/js/release/build/cmd/mooncsvw/mooncsvw.js`。输入和输出使用 UTF-8，表路径相对于元数据所在目录，只读取该目录及子目录内的本地文件。

| 操作 | 文件和参数 | 结果 |
| --- | --- | --- |
| infer | CSV 样本 | 生成可编辑 JSON，识别逗号、分号、制表符、竖线、表头、类型和空值 |
| explain | 元数据 | 每列的合并规则 rules 和逐项来源 origins |
| check / report | 元数据，可选正整数错误上限 | 简明统计或 JSON 报告。默认上限分别为 1、100 |
| nt / ttl / jsonld / dot | 元数据，可选错误上限 | 分别输出 N-Triples、Turtle、JSON-LD 和 DOT，省略操作时默认 nt |
| trace | 元数据，可选错误上限 | 每个来源一行 JSON，包含文件、记录、物理起始行、列、原值、RDF 项、规则和完整语句 |
| diff | 旧 NT 文件，参数为新 NT 文件 | 返回 add 与 delete 两个数组，元素是完整语句 |

CLI 成功退出 0，数据错误退出 1，参数、元数据和文件错误退出 2。失败时错误写入 stderr。使用 report 获取结构化诊断，达到上限时 stopped 为 true。失败时 triples 只表示已处理的候选三元组数。引号损坏后不能可靠定位后续记录，会停止读取该表。Node 运行时自身可能输出实验性 SQLite 提示，需要纯 JSON 错误流时可用 `node --no-warnings` 直接调用编译产物。

```json
{"errors":[{"file":"items.csv","record":3,"line":4,"column":"price","rule":"maxInclusive","message":"违反 maxInclusive=100"}],"triples":1,"stopped":true}
```

记录号从 1 开始并计入表头，物理行独立计数。语法错误给出发生位置和列序号，字段错误给出记录起始行与列名。先扫描结构、必填和主键，再检查引用与字段。批量报告按检查顺序生成。

## 映射约定

```json
{
  "@context": "http://www.w3.org/ns/csvw",
  "url": "items.csv",
  "dialect": {"delimiter": ",", "header": true},
  "tableSchema": {
    "aboutUrl": "https://example.org/item/{id}",
    "primaryKey": "id",
    "columns": [
      {"name": "id", "suppressOutput": true},
      {"name": "price", "required": true, "datatype": {"base":"decimal","minInclusive":"0","maxInclusive":"100"}, "propertyUrl":"https://schema.org/price"},
      {"name": "tags", "separator": "|", "null": ["","NA"], "propertyUrl":"https://schema.org/keywords"}
    ]
  }
}
```

- 表组用 tables 数组。列属性覆盖顺序为列、tableSchema、表、表组、默认值。继承 datatype、lang、null、required、separator、propertyUrl、valueUrl 和 aboutUrl。对象按整体覆盖。表的 dialect 覆盖表组 dialect。
- 非虚拟列按 CSV 顺序声明，名称唯一。默认有表头且必须和 name 一致。无表头设 header 为 false。推断器按首行是否有空值、重复值、数字或日期判断表头，全字符串表可能需要人工调整。空字符串、NA、N/A、NULL 是候选空值。前导零编号和斜杠日期优先保留为字符串。
- 支持 string、boolean、integer、decimal、date、time 和 dateTime。布尔值采用 true、false、1、0。日期采用公历 YYYY-MM-DD，时间采用 HH:mm:ss，可带小数秒和 Z 或 ±HH:mm 偏移量，日期时间用 T 连接。整数和十进制数以原文保存，不接受指数。超长数值边界建议使用 JSON 字符串。
- datatype 对象支持 base、length、minLength、maxLength、minInclusive、maxInclusive、minExclusive、maxExclusive、minimum、maximum。长度按 Unicode 码点，范围用于数值。格式掩码是本库扩展，# 表示一位数字，? 表示一个字符，其他字符按字面匹配，例如 AB-####。日期支持 yyyy-MM-dd。未实现任意正则或完整国际化格式语法。
- primaryKey 和 foreignKeys 的 columnReference 接受字符串或列名数组，目标必须按顺序对应完整主键。键按解码后原始字符串精确比较，任一外键分量为空时跳过该引用。先建全部主键索引，允许前向和循环引用。
- aboutUrl、propertyUrl、valueUrl 分别决定主体、谓词、资源对象。使用 http、https、urn 绝对地址和简单的 {列名} 变量，替换值按 UTF-8 百分号编码。保留变量 {_row} 是从 1 开始的数据行号。未设置映射时用包含表名和行号的本地 URN。外键只校验引用，生成边需要显式 valueUrl。
- suppressOutput 隐藏输出但仍检查字段。separator 拆分字面量后逐项应用空值标记。多值列不充当模板变量、键和链接列。virtual 为 true 的列放在所有物理列之后，配合 valueUrl 生成附加关系。
- trace 的 raw 为 CSV 解码后、类型转换和多值拆分前的原始单元格，虚拟列为 null。term 是转换后的 RDF 项。diff 使用两份同一序列化器生成的 NT 快照做集合差，忽略重复语句和行尾差异，最后一份来源消失时才删除关系。它不做不同 RDF 表示法之间的语义等价判断。

## MoonBit 接口

在模块中使用包名 `prowk/mooncsvw`，在 moon.pkg 中将其导入为 @csvw。完整签名见 [公开接口](../pkg.generated.mbti)。

```moonbit
fn render(spec : String, files : Map[String, String]) -> String raise @csvw.CsvwError {
  let plan = @csvw.metadata(spec)
  let graph = @csvw.convert(plan, files)
  @csvw.turtle(graph)
}
```

| 接口 | 用法 |
| --- | --- |
| infer / metadata / explain | 从样本生成草稿、编译为表计划、查询属性来源。计划可重复执行，调用方应当只读使用 |
| parse_csv / scan_csv | 读取完整字符串或迭代字符串块。scan_csv 回调接收记录号、物理行号、字段数组，返回 false 提前结束 |
| bind_rows / convert_table | 单表字段绑定及主键检查，或转换单张无外部依赖的表 |
| convert / validate | 用 URL 到文件内容的映射转换或校验，首错抛出 CsvwError |
| process_tables | 用自定义数据源、索引、解析器、规则和输出器执行计划并返回 Report |
| expand / literal | 展开 IRI 模板，生成转义后的字面量 |
| ntriples / turtle / jsonld / dot | 输出整图。json_node 和 trace 用于逐条序列化 |
| difference | 两个单行 NT 字符串迭代器输入，返回 JSON 变更集 |

[可运行扩展示例](../examples/extension/main.mbt)演示如下约定。

1. open_source 每次返回同一数据快照的新迭代器，每表读取两遍。调用方负责字节解码与资源关闭。
2. index 接收表名、序列化组合键和记录号。零表示只查询，正数表示不存在时写入，返回先前记录号或零。每次执行使用新索引，默认 memory_index。
3. parse_type 接收 Column 和单项原文，返回合法 RDF 项。可用 builtin_parser 委托内置类型。自定义语义可由列名或 effective 中的扩展属性选择。rule 可以抛出 Invalid 拒绝输入。
4. emit 接收 Evidence。库允许边验证边输出，存在错误时调用方须放弃临时结果。CLI 将结果暂存至校验成功才写 stdout。对重要文件请自行使用临时路径加原子替换，避免 shell 重定向提前截断旧文件。
