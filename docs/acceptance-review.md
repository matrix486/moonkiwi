# 验收准备复核 (`docs/acceptance-review.md`)

- **材料日期**：2026-12-23（`v0.2.2` 精确最优面硬约束锁定修复与全量验收复查）
- **适用赛期**：2026 年 12 月 MoonBit 开源大赛-十二月黑客松
- **项目与版本**：`MoonKiwi` (`matrix486/moonkiwi@0.2.2`)
- **目标账号与仓库**：`matrix486` / https://github.com/matrix486/moonkiwi （默认分支：`main`，`v0.2.2` 包代码冻结 SHA：`c7e69fd6ca2af3f2ddc0c3e399bc8bcc91446b86`）

## 2026-12-23 唯一最优软约束误报驳回整改摘要 (`v0.2.1` → `v0.2.2`)

1. **驳回原因与精确复现**：
   - 组委会指出：`diagnose/ambiguity.mbt` 的软约束端点探测会把唯一最优布局误报为存在自由区间。
   - 根因定位：`v0.2.1` 直接在原软约束求解器上调用 `add_edit_variable(v, probe_strength)` 探测有限端点。任何正探测权重 `probe_strength > 0` 都会与布局软约束目标函数竞争——当唯一最优布局的净目标斜率（reduced cost）满足 `0 < slope < probe_strength` 时（实测复现场景包括：极近竞争优先级 `@250` vs `@250.00001`、极近 `hugging_h` `250.00001` vs `250.0`、极小正优先级 `@0.00001`、或纯整数优先级 `@250` 配合大倍率 `*20000` / 纵横比 `0.00001`），软编辑变量会压过原软约束、离开最优面 `F*` 并误报虚假自由区间。
2. **`v0.2.2` 精确数学修复**：
   - **彻底移除启发式软编辑扰动**：删除 `compute_probe_strength` 及在原软约束求解器上探测端点的设计；
   - **标量变量级连通分量 + 分层权重带 `REQUIRED` 最优面硬约束锁定**：
     - 将 `(view, Left/Top/Width/Height)` 标量变量与约束做并查集连通分量分解，彻底解耦不相关轴与不相关控件；
     - 在每个分量内先用齐次衰退锥 `rec(F*)`（Rockafellar Theorem 8.7）零阈值精确认证双侧/单侧无界方向；
     - 对有界方向构建**不含任何软约束的纯 `REQUIRED` 最优面求解器 `face_solver`**：将软约束按降序权重拆分为条件良好的权重带，零违背带直接升格为 `REQUIRED`，正违背带引入显式非负违背变量 `e_j >= 0` 并用硬约束 `sum (w_j / w_band_min) * e_j <= Z*_band / w_band_min` 锁死最优面，再按权重带逐层独立复验候选端点目标值；
     - 同步将 `vfl.priority_to_strength` 对 `(0, 250)` 的严格单调下界提升至 `1e-6` 以上，避免极小合法优先级落入底层 `1e-8` 零阈值被丢弃。
   - **31 组对抗与极端压力验证全部 100% 精确通过**：所有唯一最优反例（`@250` vs `@250.00001` / `@250.0000001`、`hugging_h` 差 `1e-5`、`@0.00001`、整数 `@250` + `*20000`、`aspect_ratio=0.00001`、`@999` 违背与 `@1` 位置耦合、`@999` 平局被 `@1` 精确打破等）全部报 **0 歧义**；同时所有真正等权平局（`[100, 400]`、`[50, 90]`、多层平局 `[60, 100]` / `[50, 90]`）与无界/半无界/50 万像素视口全部返回精确区间。
3. **此前整改继承验证**：
   - `v0.2.0` 已彻底移除自研 Cassowary 求解器并直接依赖 `sgy1023-crt/cassowary@0.2.1`（4,650 个 Mooncakes 非撤回包全量索引核实零重合），仓库全量纯原创 `Apache-2.0`；`v0.2.1` 衰退锥无界认证、JSON 可空无界契约与 VFL `Span` 溯源完整保留。

## 总体状态

- **精确最优面锁定与无界/有界可行区间诊断**：已完成（31 组对抗与压力场景 100% 精确，四后端 23/23 PASS，CLI JSON 契约与外部对照全绿）
- **生态差异化与底层复用**：已完成（全量 4,650 包索引核查零重合；直接依赖 `sgy1023-crt/cassowary@0.2.1`）
- **开源许可与分发权利合规**：已完成（自有源码纯 `Apache-2.0`，`LICENSE`/`NOTICE`/`THIRD_PARTY_NOTICES.md` 齐全且零泄露）
- **公开托管、CI 与 Mooncakes 公网消费**：已完成（GitHub Release `v0.2.2`、`matrix486/moonkiwi@0.2.2` 已发布，公网 `moon add` 四后端独立消费测试各 `4/4 PASS`）
- **官方复审与验收提交**：待参赛者在截止时间前重新上传新版申报书并提交复审（官方结果以组委会审核为准）

## 证据核对表

| 要求项 | 依据文件 / 链接 / 命令 | 实际结果 | 未完成项 |
|---|---|---|---|
| 生态零重合与复用现有底座 | `moon.mod` (`import { "sgy1023-crt/cassowary@0.2.1" }`)、`vfl/`、`autolayout/`、`diagnose/`、`svg/`、`scene/` | 零自研 Cassowary 求解器重复；4,650 个 Mooncakes 包全量索引核实零重合 | 无 |
| 唯一最优软约束零误报 + 精确无界/有界区间 | `diagnose/ambiguity.mbt`、`diagnose/diagnose_test.mbt`、`scene/scene_test.mbt` | 纯 `REQUIRED` 最优面锁定 + 衰退锥无界认证；极近/极弱/大倍率/跨层唯一最优全部 0 歧义；等权与多层平局及 `(-inf, +inf)`、`[50, +inf)`、`[50, 499850]` 均精确匹配 | 无 |
| 纯 MoonBit 核心实现（零 FFI） | 全部 `.mbt` 源码 | 纯 MoonBit，仅依赖 `moonbitlang/core` 与 `sgy1023-crt/cassowary@0.2.1` | 无 |
| 真实开发历史 | https://github.com/matrix486/moonkiwi/commits/main | 27 次真实提交，全部归属 `matrix486` | 无 |
| 开源许可合规 | `moon.mod` (`Apache-2.0`)、`LICENSE`、`NOTICE`、`THIRD_PARTY_NOTICES.md` | 仓库全部源码为原创 `Apache-2.0`，外部传递依赖边界清晰声明 | 无 |
| 格式与零警告检查 | `moon fmt --check`、`moon check --deny-warn` | PASS（本地与公开 CI 均通过） | 无 |
| 库测试、形式化性质与文档测试 | 四后端 `moon test` | `wasm-gc` / `wasm` / `js` / `native` 均 **23 / 23 PASS**（21 项库/性质/端到端测试 + 2 项 README 文档测试） | 无 |
| 独立外部 VFL 对照与 CLI JSON 契约 | `node scripts/vfl_oracle.mjs`（对照 `IjzerenHein/autolayout.js`） | **8 / 8** Apple VFL 布局 **96** 项坐标匹配（误差 `0.000e+0`）+ 无界/半无界/50 万像素 + 4 组唯一最优软约束零误报 + 多层平局 CLI JSON 契约 PASS | 无 |
| 公开 CI（`v0.2.2`） | https://github.com/matrix486/moonkiwi/actions/runs/51211278340 | `v0.2.2` 公开 CI 运行记录（见链接实时状态） | 无 |
| Mooncakes 发包与公网消费 | https://mooncakes.io/docs/matrix486/moonkiwi@0.2.2 | `200 OK` 发布（42 文件，传递拉取 `sgy1023-crt/cassowary@0.2.1`），公网 `moon add` 四后端消费测试各 **4 / 4 PASS** | 无 |
| GitHub Release | https://github.com/matrix486/moonkiwi/releases/tag/v0.2.2 | 已发布，指向冻结 SHA `c7e69fd` | 无 |
