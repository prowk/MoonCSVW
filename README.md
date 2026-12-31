# MoonCSVW

[![CI](https://github.com/prowk/MoonCSVW/actions/workflows/ci.yml/badge.svg)](https://github.com/prowk/MoonCSVW/actions/workflows/ci.yml) [![Mooncakes](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fmooncakes.io%2Fapi%2Fv0%2Fmodules%2Fprowk%2Fmooncsvw&query=%24.version&label=Mooncakes&prefix=v&color=5865F2)](https://mooncakes.io/docs/prowk/mooncsvw)

用 MoonBit 将 CSV 表格转换成 RDF，校验复合键、跨表引用和字段约束。映射规则保存在 CSVW 元数据中，可在命令行、MoonBit 程序和浏览器复用。支持 N-Triples、Turtle、JSON-LD、Graphviz DOT、逐条来源记录和快照差集。

[接口与规则](docs/guide.md) · [规范覆盖和性能数据](docs/validation.md) · [扩展示例](examples/extension/main.mbt)

## 安装与最小示例

使用 [MoonBit 工具链](https://www.moonbitlang.com/download/)（`moonc` 1.0.0-rc3 或更高）。在已有 MoonBit 模块根目录安装库：

```sh
moon add prowk/mooncsvw@0.1.0
```

如果先在空白库中运行下面的测试，在 `moon.pkg` 中声明测试专用导入。这样使用 `--deny-warn` 时也不会因业务代码尚未使用依赖而报错。

```moonbit
import {
  "prowk/mooncsvw" @csvw,
} for "test"
```

将以下代码保存为同包的 `csvw_test.mbt`，运行 `moon test --target js`。该示例从两行数据推断规则，检查并转换为四条 RDF 语句。

```moonbit
test "csvw" {
  let csv = "id,name\n1,Alice\n2,Bob"
  let plan = @csvw.metadata(@csvw.infer(csv).stringify())
  let graph = @csvw.convert_table(plan[0], csv)
  assert_eq(graph.length(), 4)
}
```

在业务代码中使用时，移除 `for "test"`，或将 `"prowk/mooncsvw" @csvw,` 合并到已有的普通 import 块。

## 从源码运行命令行

CLI 还需要 Node.js 22.14 或更高版本。

```sh
git clone https://github.com/prowk/MoonCSVW.git
cd MoonCSVW
moon run cmd/mooncsvw -- examples/team/metadata.json check
moon run cmd/mooncsvw -- examples/team/metadata.json ttl
```

[员工与部门](examples/team/metadata.json)包含 3 名员工和 2 个部门，生成 10 条三元组。两名员工都指向研发部。示例中的 NA 被识别为空值，缺失的职级不生成属性。

```nt
<https://example.org/person/1> <https://example.org/memberOf> <https://example.org/team/R%26D> .
<https://example.org/team/R%26D> <https://example.org/name> "研发部"@zh .
```

[商品与库存](examples/catalog/metadata.json)通过国家和 SKU 的组合区分同名商品。多值标签拆成独立属性，虚拟列补充 RDF 类型。该示例应产生 14 条三元组。

## 使用自己的数据

从仓库根目录运行。假设 `data.csv` 在仓库外的 `$HOME/datasets` 目录，请将变量 `D` 设为实际数据目录的绝对路径。PowerShell 用户将第一行改为 `$D = "D:/datasets"`，旧版 Windows PowerShell 请显式使用 UTF-8 保存输出。

**首次导入**，将 `metadata.json` 生成在 CSV 同一目录，便于工具按文件名找到数据。

```sh
D="$HOME/datasets"
moon run cmd/mooncsvw -- "$D/data.csv" infer > "$D/metadata.json"
moon run cmd/mooncsvw -- "$D/metadata.json" explain
```

检查表头、空值和 `csvw:review` 提示。若数据会重新排序，建议先用稳定的业务键配置 `aboutUrl`，避免行号变化被误判为数据变化。校验通过后，将第一次导出保存为基线 `previous.nt`。

```sh
moon run cmd/mooncsvw -- "$D/metadata.json" report 50
moon run cmd/mooncsvw -- "$D/metadata.json" nt > "$D/previous.nt"
```

**更新 `data.csv` 后**，复用原有元数据，校验通过后导出 `current.nt`，再与基线比较。`diff` 返回新增的 `add` 和删除的 `delete` 两组语句。

```sh
moon run cmd/mooncsvw -- "$D/metadata.json" report 50
moon run cmd/mooncsvw -- "$D/metadata.json" nt > "$D/current.nt"
moon run cmd/mooncsvw -- "$D/previous.nt" diff "$D/current.nt"
moon run cmd/mooncsvw -- "$D/metadata.json" trace > "$D/sources.jsonl"
```

需要图形预览时安装 Graphviz 并运行：

```sh
moon run cmd/mooncsvw -- examples/catalog/metadata.json dot | dot -Tsvg -o graph.svg
```

## 本地浏览器预检

```sh
moon build --release
node tools/serve.mjs
```

打开 [127.0.0.1:8173](http://127.0.0.1:8173/)，选择单表文件或编辑样例，检查推断结果后点击“校验并预览”。页面最多显示 50 条错误和 20 条来源记录。可保存规则供下次使用，运行 CLI 前请确认 url 与文件名一致。浏览器读取整份文件，大表请用 CLI。服务器仅提供页面和编译后的核心模块。

## 验证

```sh
moon check
moon test
moon test --target wasm-gc
moon run examples/extension
moon build --release
node tools/smoke.mjs
node bench/run.mjs 50000
```

项目采用 [Apache-2.0](LICENSE)。公开测试数据的许可见 [THIRD_PARTY.md](THIRD_PARTY.md)。
