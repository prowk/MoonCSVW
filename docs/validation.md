# 验证与性能

## 复现

在仓库根目录运行：

```sh
moon check
moon test --target js --deny-warn
moon test --target wasm-gc --deny-warn
moon build --release
node tools/smoke.mjs
node bench/run.mjs 50000
```

GitHub Actions 在 Linux、Windows 和 macOS 上执行严格检查、发布构建、双后端测试、集成脚本与扩展示例。核心测试在 JS 和 Wasm-GC 后端执行相同断言，覆盖分块解析、元数据推断与继承、复合键和循环引用、日期与小数边界、错误定位、图序列化、溯源与快照差集。文件系统、SQLite 和命令行由 Node.js 提供，浏览器示例使用 JS 模块。集成脚本验证两种索引导出一致性、跨 64 KiB 的 UTF-8 字符、错误码、来源记录、浏览器接口与快照差集。

## 规范范围

参考 [CSVW 元数据](https://www.w3.org/TR/tabular-metadata/) 和 [CSV2RDF](https://www.w3.org/TR/csv2rdf/)。公开验证用例来自 [W3C CSVW Test Suite](https://w3c.github.io/csvw/tests/)，见 [本地断言](../standard_wbtest.mbt) 和 [许可](../THIRD_PARTY.md)。

| 用例 | 检查目标 | JS | Wasm-GC |
| --- | --- | --- | --- |
| test231 | 接受唯一单列键 | 通过 | 通过 |
| test232 | 拒绝重复单列键 | 通过 | 通过 |
| test233 | 接受唯一复合键 | 通过 | 通过 |
| test234 | 拒绝重复复合键 | 通过 | 通过 |

仅对这些用例的主键判定作对照。没有覆盖整个 W3C 测试集。当前工具读取显式本地元数据，不处理远程上下文发现、任意 URI 模板表达式、完整类型词汇或空白节点同构。默认 URN、格式掩码、JSONL 溯源和快照差集是本库行为。未识别的元数据属性可能被忽略，使用前可通过 explain 查看生效规则。

## 索引与临时空间

默认索引预算 33,554,432 字节。设置环境变量 CSVW_INDEX_BYTES 改变阈值，设为 0 在首次写入主键时直接使用磁盘。按序列化键的 UTF-16 长度及固定开销估算内存，超过阈值将已有键迁入临时 SQLite 文件，后续按组合键散列路由到至多 16 张分区表。CSVW_STATS=1 时在 stderr 输出索引类型、索引文件大小、临时数据总量和进程峰值 RSS。

该预算只控制键索引的切换。运行时、单条记录、诊断、文件缓存和输出缓冲仍需内存。建议足够大的数据集使用 check、report、nt、trace 或 jsonld。CLI 每次读取 64 KiB，校验成功后按块发送暂存结果。Turtle 和 DOT 需要持有整图，infer 读取给定样本全文，diff 在内存中比较两份快照。SQLite 为 Node 内置模块，Node.js 22.14 可能输出实验性功能提示。

## 实测

Windows，Node.js 22.14.0，moon 0.1.20261104，JS release 构建。基准脚本生成 50,000 名员工和 50,000 个部门，以两张 CSV 的数据记录之和计算吞吐量。每个模式单独启动进程，包含读取、索引、校验、序列化与输出时间，排除构建、造数和哈希计算。

| 索引预算 | 模式 | 耗时 | 输入行/秒 | 峰值 RSS (KiB) | 索引文件 (B) | 临时总量含输出 (B) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 256 MiB | 内存 | 1.997 s | 50,083 | 83,976 | 0 | 18,722,258 |
| 64 KiB | 磁盘 | 2.810 s | 35,592 | 84,196 | 4,022,272 | 22,744,530 |

两次都生成 200,000 条 N-Triples，输出 SHA-256 均为 `0a81c46f15b6c861a26f8b02e70af3e2c8149cebbb326c06ca6dd75a9abf21b3`。本次测量磁盘模式峰值略高，不能据此推断磁盘索引在所有规模都节省进程内存。脚本将子进程输出收集到父进程比对，表格仅报告被测 CLI 进程的 RSS。不同设备及缓存状态会影响耗时。
