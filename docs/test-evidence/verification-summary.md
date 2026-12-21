# 测试与独立对照验证记录 (`docs/test-evidence/verification-summary.md`)

- **核验日期**：2026-12-21（`v0.2.0` 架构重构：移除重复 Cassowary 内核、直接依赖 `sgy1023-crt/cassowary@0.2.1`，聚焦 VFL 编译器 + AutoLayout + MUS/歧义诊断 + SVG 导出）
- **工具链版本**：`moon 0.1.20261126 (ccd306a)` / `moonc v1.0.0-rc1+3c0520448` / `moonrun 0.1.20261126`
- **本地环境**：Windows x64，Node.js `v22.15.0`（独立外部参考实现 `autolayout` / `autolayout.js`）

## 1. 格式、静态检查与四后端测试矩阵

> 计数口径说明：总计 **18** 项测试 = **16** 项库内单元/性质/端到端测试（`vfl` 4 + `autolayout` 3 + `diagnose` 3 + `svg` 2 + `scene` 3 + 门面 1）+ **2** 项 `README.mbt.md` 文档测试（均独立于公网注册表消费者测试计数）。

| 检查项 | 命令 | 结果 |
|---|---|---|
| 格式检查 | `moon fmt --check` | PASS |
| 静态检查（零警告） | `moon check --deny-warn` | PASS |
| `wasm-gc` 后端测试 | `moon test --target wasm-gc` | **18 / 18 PASS** |
| `wasm` 后端测试 | `moon test --target wasm` | **18 / 18 PASS** |
| `js` 后端测试 | `moon test --target js` | **18 / 18 PASS** |
| `native` 后端测试 | `moon test --target native` | **18 / 18 PASS** |
| CLI 演示与 VFL 命令行 | `moon run cmd/moonkiwi -- demo` & `vfl ...` | PASS |

## 2. 独立外部 VFL 参考实现对照验证（`autolayout.js`）

- **脚本**：`scripts/vfl_oracle.mjs`（对照独立安装的 MIT 开源 Apple VFL 引擎 `IjzerenHein/autolayout.js`）
- **实测结果**：
  - `VFL ORACLE PASS: 8/8 Apple VFL layouts matched autolayout.js (96 coordinate checks, max_abs_err=0.000e+0)`
  - 覆盖标准间距等宽两栏、固定侧边栏+流式编辑区、Header/Body/Footer 纵向栈、三等宽卡片、复合 `>=`/`==@priority` 宽窄视口优先级压缩、无缝工具栏、2×2 仪表盘网格全部 8 组布局、96 项视图坐标，最大误差 **`0.000e+0`**。

## 3. 形式化诊断性质验证（MUS 极小性与歧义区间）

- `diagnose/diagnose_test.mbt` 对 MUS 冲突核心执行穷举极小性验证：验证 `MUS` 本身不可满足、无关纵向约束被完全排除、且移除 `MUS` 中**任意单条约束**均恢复可满足性，并精确计算最小松弛违背 `124.0`。
- 歧义探测验证对固定视图报告 `0` 歧义，对 `H:|-(>=50)-[floater(100)]-(>=50)-|` 在 `500px` 视口下精确检出 `floater.left` 可行区间 `[50.0, 350.0]`。

## 4. 打包归档与公网独立消费验证

- 独立公网注册表消费者验证记录见 [docs/release.md](../release.md)（与本表库测试计数严格分开统计）。
