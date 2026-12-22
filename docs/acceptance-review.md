# 验收准备复核 (`docs/acceptance-review.md`)

- **材料日期**：2026-12-22（`v0.2.1` 欠约束无界可行区间精确修复与全量验收复查）
- **适用赛期**：2026 年 12 月 MoonBit 开源大赛-十二月黑客松
- **项目与版本**：`MoonKiwi` (`matrix486/moonkiwi@0.2.1`)
- **目标账号与仓库**：`matrix486` / https://github.com/matrix486/moonkiwi （默认分支：`main`，`v0.2.1` 包代码冻结 SHA：`dac38ff72bec038063682acdbe52b320727ab626`）

## 2026-12-22 欠约束无界诊断驳回整改摘要 (`v0.2.0` → `v0.2.1`)

1. **驳回原因核实**：
   - 组委会指出 `v0.2.0` 的欠约束诊断不能给出精确可行区间：水平位置完全自由的控件（如 `H:[box(100)]`, `V:|-20-[box(40)]`）会在 JSON 中输出固定的有限探测区间 `[-100000, 100000]`，而非无界结果。
   - 代码排查定位到两处根因：
     1. `diagnose/ambiguity.mbt` 使用固定探测目标 `±100,000` 与 `±50,000` 启发式阈值，既会导致超大有限视口被截断/误判，又在 `AmbiguousAttribute` 中把无界端存为虚假有限浮点数 `±100000.0`；
     2. `scene/scene.mbt` 序列化 `ambiguities[]` 时丢弃了 `unbounded_low`/`unbounded_high`，直接把 `±100000.0` 写成 JSON 数值。
2. **`v0.2.1` 数学与契约彻底修复**：
   - **齐次衰退锥精确无界判定（Rockafellar Theorem 8.7）**：在 `diagnose/ambiguity.mbt` 中对全部硬约束及正权重软约束构建齐次衰退锥 `rec(F*)`（`constant = 0`、去除超视图常数项），通过检验 `d_v == +1` 与 `d_v == -1` 是否可行，**零魔法阈值**精确判定双侧无界 `(-inf, +inf)` 与单侧半无界 `[a, +inf)` / `(-inf, b]`；
   - **可空类型与动态倍增有界探测**：`AmbiguousAttribute.min_feasible` / `max_feasible` 改为 `Double?`（无界为 `None`），对认证为有界的方向按最小软约束斜率动态计算探测权重并几何倍增目标值直至触碰真实可行面边界（实测 `500,000px` 视口精确返回 `[50, 499850]`、`@1` 软约束零破坏）；
   - **JSON / CLI / SVG 无损契约**：JSON `ambiguities[]` 显式输出 `baseline`、可空 `min_feasible`/`max_feasible`（无界为 `null`）、`unbounded_low`、`unbounded_high` 与数学区间字符串 `interval`（如 `"(-inf, +inf)"`、`"[50, +inf)"`、`"[50, 350]"`）；CLI 与 SVG `<title>` 同步使用 `format_interval()`；
   - **VFL 源码 `Span` 溯源落库**：`vfl.LayoutConstraint` 与 JSON `conflicts_mus[]` 补齐精确源码字节范围 `span`。
3. **此前整改继承验证**：
   - `v0.2.0` 已彻底删除自研 Cassowary 求解器并直接依赖 `sgy1023-crt/cassowary@0.2.1`（4,650 个 Mooncakes 非撤回包全量索引核实 VFL/AutoLayout/MUS/歧义/SVG 零重合），仓库全量纯原创 `Apache-2.0`。

## 总体状态

- **精确欠约束可行区间与无界契约修复**：已完成（齐次衰退锥精确认证 + 四后端 21/21 PASS + CLI JSON 契约验证通过）
- **生态差异化与底层复用**：已完成（全量 4,650 包索引核查零重合；直接依赖 `sgy1023-crt/cassowary@0.2.1`）
- **开源许可与分发权利合规**：已完成（自有源码纯 `Apache-2.0`，`LICENSE`/`NOTICE`/`THIRD_PARTY_NOTICES.md` 齐全且零泄露）
- **公开托管、CI 与 Mooncakes 公网消费**：已完成（GitHub Release `v0.2.1`、`matrix486/moonkiwi@0.2.1` 已发布，公网 `moon add` 四后端独立消费测试各 `3/3 PASS`）
- **官方复审与验收提交**：待参赛者在截止时间前重新上传新版申报书并提交复审（官方结果以组委会审核为准）

## 证据核对表

| 要求项 | 依据文件 / 链接 / 命令 | 实际结果 | 未完成项 |
|---|---|---|---|
| 生态零重合与复用现有底座 | `moon.mod` (`import { "sgy1023-crt/cassowary@0.2.1" }`)、`vfl/`、`autolayout/`、`diagnose/`、`svg/`、`scene/` | 零自研 Cassowary 求解器重复；4,650 个 Mooncakes 包全量索引核实零重合 | 无 |
| 精确欠约束无界/半无界/超大有限区间 | `diagnose/ambiguity.mbt`、`diagnose/diagnose_test.mbt`、`scene/scene.mbt`、`scene/scene_test.mbt` | 水平自由控件 JSON 输出 `min_feasible:null, max_feasible:null, unbounded_low:true, unbounded_high:true, interval:"(-inf, +inf)"`；半无界 `[50, +inf)`、`(-inf, 350]`、`[0, +inf)` 与 `500,000px` 视口 `[50, 499850]` 均精确通过 | 无 |
| 纯 MoonBit 核心实现（零 FFI） | 全部 `.mbt` 源码 | 纯 MoonBit，仅依赖 `moonbitlang/core` 与 `sgy1023-crt/cassowary@0.2.1` | 无 |
| 真实开发历史 | https://github.com/matrix486/moonkiwi/commits/main | 25 次真实提交，全部归属 `matrix486` | 无 |
| 开源许可合规 | `moon.mod` (`Apache-2.0`)、`LICENSE`、`NOTICE`、`THIRD_PARTY_NOTICES.md` | 仓库全部源码为原创 `Apache-2.0`，外部传递依赖边界清晰声明 | 无 |
| 格式与零警告检查 | `moon fmt --check`、`moon check --deny-warn` | PASS（本地与公开 CI 均通过） | 无 |
| 库测试、形式化性质与文档测试 | 四后端 `moon test` | `wasm-gc` / `wasm` / `js` / `native` 均 **21 / 21 PASS**（19 项库/性质/端到端测试 + 2 项 README 文档测试） | 无 |
| 独立外部 VFL 对照与 CLI JSON 契约 | `node scripts/vfl_oracle.mjs`（对照 `IjzerenHein/autolayout.js`） | **8 / 8** Apple VFL 布局 **96** 项坐标全部匹配（最大误差 `0.000e+0`）+ 无界/半无界/超大有限 CLI JSON 契约 PASS | 无 |
| 公开 CI（`v0.2.1`） | https://github.com/matrix486/moonkiwi/actions/runs/51041960456 | `ubuntu-latest` / `windows-latest` 已全绿（`macos-latest` 同队列执行） | 无 |
| Mooncakes 发包与公网消费 | https://mooncakes.io/docs/matrix486/moonkiwi@0.2.1 | `200 OK` 发布（42 文件，传递拉取 `sgy1023-crt/cassowary@0.2.1`），公网 `moon add` 四后端消费测试各 **3 / 3 PASS** | 无 |
| GitHub Release | https://github.com/matrix486/moonkiwi/releases/tag/v0.2.1 | 已发布，指向冻结 SHA `dac38ff` | 无 |
