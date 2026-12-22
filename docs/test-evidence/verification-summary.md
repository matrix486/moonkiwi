# 测试与独立对照验证记录 (`docs/test-evidence/verification-summary.md`)

- **核验日期**：2026-12-22（`v0.2.1` 精确欠约束可行区间修复：基于 Rockafellar 定理 8.7 齐次衰退锥认证无界方向 + 动态倍增有界探测 + JSON 可空无界契约与 VFL 源码 `Span` 溯源）
- **工具链版本**：`moon 0.1.20261126 (ccd306a)` / `moonc v1.0.0-rc1+3c0520448` / `moonrun 0.1.20261126`
- **本地环境**：Windows x64，Node.js `v22.15.0`（独立外部参考实现 `autolayout` / `autolayout.js`）

## 1. 格式、静态检查与四后端测试矩阵

> 计数口径说明：总计 **21** 项测试 = **19** 项库内单元/性质/端到端测试（`vfl` 4 + `autolayout` 3 + `diagnose` 5 + `svg` 2 + `scene` 4 + 门面 1）+ **2** 项 `README.mbt.md` 文档测试（均独立于公网注册表消费者测试计数）。

| 检查项 | 命令 | 结果 |
|---|---|---|
| 格式检查 | `moon fmt --check` | PASS |
| 静态检查（零警告） | `moon check --deny-warn` | PASS |
| `wasm-gc` 后端测试 | `moon test --target wasm-gc` | **21 / 21 PASS** |
| `wasm` 后端测试 | `moon test --target wasm` | **21 / 21 PASS** |
| `js` 后端测试 | `moon test --target js` | **21 / 21 PASS** |
| `native` 后端测试 | `moon test --target native` | **21 / 21 PASS** |
| CLI 演示、VFL 与 JSON 命令行 | `moon run cmd/moonkiwi -- demo / vfl / solve-json / svg-json` | PASS |

## 2. 独立外部 VFL 参考实现与 CLI JSON 契约验证（`autolayout.js`）

- **脚本**：`scripts/vfl_oracle.mjs`（对照独立安装的 MIT 开源 Apple VFL 引擎 `IjzerenHein/autolayout.js` + 端到端 CLI JSON 契约断言）
- **实测结果**：
  - `VFL ORACLE PASS: 8/8 Apple VFL layouts matched autolayout.js (96 coordinate checks, max_abs_err=0.000e+0)`
  - `AMBIGUITY CONTRACT PASS: unbounded (-inf, +inf), half-bounded [50, +inf), and huge finite [50, 499850] verified via CLI JSON`
  - 覆盖标准间距等宽两栏、固定侧边栏+流式编辑区、Header/Body/Footer 纵向栈、三等宽卡片、复合 `>=`/`==@priority` 宽窄视口优先级压缩、无缝工具栏、2×2 仪表盘网格全部 8 组布局、96 项视图坐标，最大误差 **`0.000e+0`**。

## 3. 形式化诊断性质验证（MUS 极小性、衰退锥无界判定与超大有限边界）

- `diagnose/diagnose_test.mbt`：
  - **MUS 极小性穷举验证**：验证 `MUS` 本身不可满足、无关纵向约束被完全排除、所有 VFL 冲突约束均携带精确 `Span`、移除 `MUS` 中**任意单条约束**均恢复可满足性，并精确计算最小松弛违背 `124.0`。
  - **精确无界与半无界判定**：
    - 水平位置完全自由（`H:[free_x(100)]`, `V:|-20-[free_x(40)]`）：精确输出 `min_feasible = None`、`max_feasible = None`、`unbounded_low = true`、`unbounded_high = true`、`interval = "(-inf, +inf)"`（JSON 为 `"min_feasible":null,"max_feasible":null,"unbounded_low":true,"unbounded_high":true,"interval":"(-inf, +inf)"`）；
    - 左有界右无界（`H:|-(>=50)-[right_open(100)]`）：精确输出 `[50, +inf)`；
    - 左无界右有界（`H:[left_open(100)]-(>=50)-|` 于 `500px`）：精确输出 `(-inf, 350]`；
    - 自由宽与自由位置（`H:[box]`）：`left` 为 `(-inf, +inf)`，`width` 为 `[0, +inf)`（保留隐式 `width >= 0` 下界）。
  - **超大有限视口与弱软约束精度**：
    - `500,000px` 超大视口下 `H:|-(>=50)-[wide(100)]-(>=50)-|` 精确输出有限区间 `[50, 499850]`（`unbounded_low=false, unbounded_high=false`），无任何固定阈值截断或误判；
    - 最低 VFL 优先级 `@1` 软约束与多视图耦合场景下，探测强度自动按最小软约束斜率下调，精确锁定 `a.width = 150` 并输出 `a.left ∈ [50, 190]`、`b.left ∈ [210, 350]`、`b.width ∈ [100, 240]`。

## 4. 打包归档与公网独立消费验证

- 独立公网注册表消费者验证记录见 [docs/release.md](../release.md)（与本表库测试计数严格分开统计）。
