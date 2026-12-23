# 测试与独立对照验证记录 (`docs/test-evidence/verification-summary.md`)

- **核验日期**：2026-12-23（`v0.2.2` 精确最优面硬约束锁定修复：彻底移除原软约束求解器上的弱编辑变量扰动探测，改用变量级连通分量 + 分层权重带 `REQUIRED` 硬约束锁定精确最优面 `F* = { y in P | Z(y) <= Z* }` 与独立目标复验）
- **工具链版本**：`moon 0.1.20261126 (ccd306a)` / `moonc v1.0.0-rc1+3c0520448` / `moonrun 0.1.20261126`
- **本地环境**：Windows x64，Node.js `v22.15.0`（独立外部参考实现 `autolayout` / `autolayout.js`）

## 1. 格式、静态检查与四后端测试矩阵

> 计数口径说明：总计 **23** 项测试 = **21** 项库内单元/性质/端到端测试（`vfl` 4 + `autolayout` 3 + `diagnose` 7 + `svg` 2 + `scene` 4 + 门面 1）+ **2** 项 `README.mbt.md` 文档测试（均独立于公网注册表消费者测试计数）。

| 检查项 | 命令 | 结果 |
|---|---|---|
| 格式检查 | `moon fmt --check` | PASS |
| 静态检查（零警告） | `moon check --deny-warn` | PASS |
| `wasm-gc` 后端测试 | `moon test --target wasm-gc` | **23 / 23 PASS** |
| `wasm` 后端测试 | `moon test --target wasm` | **23 / 23 PASS** |
| `js` 后端测试 | `moon test --target js` | **23 / 23 PASS** |
| `native` 后端测试 | `moon test --target native` | **23 / 23 PASS** |
| CLI 演示、VFL 与 JSON 命令行 | `moon run cmd/moonkiwi -- demo / vfl / solve-json / svg-json` | PASS |

## 2. 独立外部 VFL 参考实现与 CLI JSON 契约验证（`autolayout.js`）

- **脚本**：`scripts/vfl_oracle.mjs`（对照独立安装的 MIT 开源 Apple VFL 引擎 `IjzerenHein/autolayout.js` + 端到端 CLI JSON 契约断言）
- **实测结果**：
  - `VFL ORACLE PASS: 8/8 Apple VFL layouts matched autolayout.js (96 coordinate checks, max_abs_err=0.000e+0)`
  - `AMBIGUITY CONTRACT PASS: unbounded (-inf, +inf), half-bounded [50, +inf), and huge finite [50, 499850] verified via CLI JSON`
  - `OPTIMAL-FACE EXACTNESS PASS: 4 unique-optimal soft regressions (0 ambiguities) + multi-tier tie [60, 100]/[50, 90] verified`

## 3. 形式化诊断性质验证（MUS 极小性、衰退锥无界判定与最优面精确锁定）

- `diagnose/diagnose_test.mbt`：
  - **MUS 极小性穷举验证**：验证 `MUS` 本身不可满足、无关纵向约束被完全排除、所有 VFL 冲突约束均携带精确 `Span`、移除 `MUS` 中**任意单条约束**均恢复可满足性，并精确计算最小松弛违背 `124.0`。
  - **精确无界与半无界判定**：水平完全自由 `(-inf, +inf)`、左有界右无界 `[50, +inf)`、左无界右有界 `(-inf, 350]`、隐式宽度 `[0, +inf)` 及 `500,000px` 超大有限视口 `[50, 499850]` 均精确匹配。
  - **唯一最优软约束零误报回归**：极近竞争优先级（`@250` vs `@250.00001` 与 `@250.0000001`）、极近固有 `hugging_h`（`250.00001` vs `250.0`）、极小正优先级（`@0.00001`）、整数 `@250` 配合大倍率 `*20000` 及 `aspect_ratio = 0.00001`、`@999` 违背与 `@1` 满足位置耦合、`@999` 平局被 `@1` 精确打破，全部精确报告 **0 歧义（唯一最优）**。
  - **等权与分带平局精确最优面区间**：等权竞争 `H:|[a(==100@500)][b(==100@500)]|` 精确返回 `[100, 400]`；`@999` 平局叠加低层 `>=60@1` 精确收窄为 `a.width ∈ [60, 100]`、`b.width ∈ [50, 90]`。

## 4. 打包归档与公网独立消费验证

- 独立公网注册表消费者验证记录见 [docs/release.md](../release.md)（与本表库测试计数严格分开统计）。
