# MoonKiwi v0.2.2 项目方案 (`project-proposal.md`)

- **项目名称**：MoonKiwi — 基于 `sgy1023-crt/cassowary` 的 Apple AutoLayout VFL 编译器、响应式布局与约束冲突/歧义诊断引擎
- **项目类型**：生态上层原创扩展（直接复用 MoonBit 社区已有底层求解器 `sgy1023-crt/cassowary@0.2.1`，零重复造求解器；原创实现 VFL 编译器、AutoLayout 视图语义、MUS 冲突隔离、歧义区间探测与 SVG 导出；Apache-2.0）
- **定位**：零 FFI、跨 `wasm-gc` / `wasm` / `js` / `native` 全后端的声明式约束布局编译与可诊断工具链。
- **全量注册表查重记录（2026-12-21）**：直接扫描本机 `moon update` 拉取的 `mooncakes.io` 官方 Git 索引全部 **4,650** 个包与 GitHub `language:MoonBit` 仓库：
  - 底层 Cassowary 求解器已存在 `sgy1023-crt/cassowary@0.2.1` → **本项目 `v0.2.0` 已彻底移除自研 Cassowary 求解器并直接声明依赖 `sgy1023-crt/cassowary@0.2.1`**；
  - `vfl`（Visual Format Language 编译器）：Mooncakes **0** 包、GitHub **0** 仓；
  - `autolayout`（Intrinsic Hugging/Compression + 响应式断点 + MUS 冲突最小核 + 欠约束歧义区间诊断）：Mooncakes **0** 包、GitHub **0** 仓。

## 目标能力—实现范围—验收方式

| 目标能力 | 规范/对照依据 | 实现范围与排除项 | 验收方式 |
|---|---|---|---|
| **VFL 词法、语法解析与 IR 编译器 (`vfl/`)** | Apple AutoLayout VFL 规范 & `autolayout.js` | `H:`/`V:`/`HV:`、超视图 `|`、标准/数值/Metric/谓词间距、复合视图谓词、视图相对倍率 `==super*0.5`、1..1000 优先级映射、对齐选项、带字节 Span 的错误诊断；**排除**嵌套子视图坐标递归 | 单元测试 + 与独立 Node.js `autolayout.js` 跑 8 组 VFL 布局 96 项坐标差分对照（最大误差 `0.000e+0`） |
| **AutoLayout 视图引擎与响应式断点 (`autolayout/`)** | Apple UIKit AutoLayout 语义 + `sgy1023-crt/cassowary@0.2.1` | `ViewConfig`（`intrinsic_width`/`height`、`hugging`、`compression_resistance`）、`BreakpointRule` 多视口断点切换、下沉至 `@cassowary.Solver` 与最大硬约束违背校验 | 宽/窄容器 Hugging vs Compression 竞争测试、移动/桌面断点切换测试、纵横比测试 |
| **MUS 冲突最小核与歧义区间诊断 (`diagnose/`)** | Deletion-based MUS/IIS（Junker 2004）、衰退锥无界判定（Rockafellar Thm 8.7）与最优面硬约束锁定 (`Z(y) <= Z*`) | 不可满足时提取精确不可约冲突核心 MUS（含原始 VFL 源码跨度 `Span`）并按最小松弛违背排序修复建议；可满足时按标量变量连通分量分解，先用齐次衰退锥精确判定双侧/单侧无界方向，再以纯 `REQUIRED` 硬约束分权重带锁死精确最优面 `F*`（零违背带直接升格为 `REQUIRED`，正违背带以显式非负违背变量锁死 `sum w_j e_j <= Z*`），彻底杜绝启发式软扰动破坏唯一最优解，输出精确 `[a, b]` / `[a, +inf)` / `(-inf, b]` / `(-inf, +inf)`（JSON 无界端序列化为 `null` 并附带 `unbounded_low`/`unbounded_high`/`interval`） | 形式化性质测试证明 MUS 极小性、双侧/半无界判定、超大视口 `500,000px` 精确边界、极近/极弱/大倍率唯一最优软约束零误报以及等权/分带平局精确最优面区间 |
| **SVG 线框可视化、JSON 引擎与 CLI (`svg/`, `scene/`, `cmd/moonkiwi/`)** | 自包含矢量可视化与工具链互操作 | 输出标注 `[AMBIGUOUS]` 虚线框的 SVG 线框图或红色 MUS 冲突诊断卡；声明式 JSON 解析与全后端 CLI（`demo`/`vfl`/`solve-json`/`svg-json`）；**排除**交互式 DOM/GUI 渲染运行时 | 四后端单元测试 + README 文档测试 + 清洁环境 CLI 与公网 `moon add` 消费验证 |
