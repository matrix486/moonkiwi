# MoonKiwi 项目申报书

- **项目名称**：MoonKiwi — 基于 `sgy1023-crt/cassowary` 的 Apple AutoLayout VFL 编译器、响应式布局与约束冲突/歧义诊断引擎
- **项目类型与方向**：生态上层原创扩展 / 声明式约束布局编译与可诊断工具链（纯 MoonBit、零 FFI，跨 `wasm-gc`/`wasm`/`js`/`native` 全后端可用）
- **复用底座与开源许可**：本项目在 `moon.mod` 中直接依赖社区已有求解器 `sgy1023-crt/cassowary@0.2.1`（BSD-3-Clause），**不含任何重复实现的 Cassowary 求解器代码**。本仓库全部源码为原创 `Apache-2.0` 许可（[LICENSE](LICENSE)，外部依赖边界见 [NOTICE](NOTICE) 与 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)）。
- **参赛者 GitHub ID**：`matrix486`
- **GitHub 仓库链接**：https://github.com/matrix486/moonkiwi （公开仓库，默认分支 `main`，含 27 次真实提交）
- **Mooncakes 包页面**：https://mooncakes.io/docs/matrix486/moonkiwi@0.2.2 （Release: https://github.com/matrix486/moonkiwi/releases/tag/v0.2.2 ）

## 生态差异、查重核验与核心能力（`v0.2.2`）

经直接扫描本机 `moon update` 拉取的 `mooncakes.io` 官方 Git 索引全部 **4,650** 个非撤回包与 GitHub `language:MoonBit` 仓库，`MoonKiwi` 在复用底层数值求解器 `sgy1023-crt/cassowary@0.2.1` 之上贡献了 4 项生态 **0 重合**的上层能力：

1. **Apple AutoLayout VFL 编译器 (`vfl/`)**：完整 VFL 词法/递归下降语法解析器、带字节跨度的错误诊断、`1..1000` 严格单调优先级映射及携带精确源码 `Span` 的溯源 IR 编译（支持 `H:`/`V:`/`HV:`、超视图边界、Metric、复合谓词、倍率约束与对齐选项）。
2. **AutoLayout 语义与响应式断点引擎 (`autolayout/`)**：实现 Apple UIKit 风格的 `intrinsic_width`/`intrinsic_height` 固有尺寸、`Content Hugging` 与 `Compression Resistance` 竞争约束，以及多视口宽度下的 `BreakpointRule` 自动断点切换。
3. **MUS 冲突最小核与精确最优面可行区间诊断 (`diagnose/`)**：
   - **过约束冲突定位**：基于 Deletion-based 算法隔离不可约冲突最小核（MUS/IIS），溯源至原始 VFL 语句与字节范围 `Span`，并按最小松弛违背排序输出修复建议。
   - **欠约束精确可行区间（`v0.2.2` 衰退锥 + 纯 `REQUIRED` 最优面硬约束锁定）**：按标量变量连通分量分解后，先用最优面齐次衰退锥 `rec(F*)`（Rockafellar 定理 8.7）零阈值精确认证双侧无界 `(-inf, +inf)` 与单侧半无界 `[a, +inf)` / `(-inf, b]`；再对有界方向构建**不含任何软约束的纯 `REQUIRED` 最优面求解器**（分条件权重带将零违背带直接升格为 `REQUIRED`，正违背带以显式非负违背变量锁死 `sum w_j e_j <= Z*`）并逐带独立复验目标值——彻底杜绝软扰动探测把唯一最优软约束布局误报为自由区间。API 以 `Double?` 表达端点，JSON 将无界端序列化为 `null` 并显式附带 `baseline`、`unbounded_low`、`unbounded_high` 与 `interval`。
4. **自包含 SVG 线框与诊断可视化 + 声明式 JSON/CLI (`svg/`, `scene/`, `cmd/moonkiwi/`)**：将求解布局、欠约束 `[AMBIGUOUS]` 虚线高亮（含精确区间注释）与红色 MUS 冲突诊断卡直接导出为自包含 SVG，提供全后端命令行与 JSON 接口。

## 预期使用场景（3 个完整端到端场景）

1. **多视口响应式表单/工作台布局编译**：输入 Apple VFL 规则、控件固有尺寸（标签高 Hugging、输入框低 Compression）及移动/桌面视口断点规则；引擎按视口宽度切换断点并下沉至 `sgy1023-crt/cassowary` 求解，输出精确像素矩形。
2. **过约束 VFL 布局的自动化冲突定位与最小修复**：当约束集不可满足时，`diagnose_program` 剔除无关约束并提取极小不可满足核心（MUS）对应的原始 VFL 语句与字节跨度 `span`，输出按最小松弛量排序的修复建议。
3. **欠约束自由度静态审计与 SVG 线框出图**：对可满足布局在精确最优面 `F*` 上判定自由区间，在 JSON/CLI 中准确区分唯一最优软约束布局（`ambiguities: []`）、完全自由控件（`min_feasible: null, max_feasible: null, interval: "(-inf, +inf)"`）、半开放约束（`"[50, +inf)"`）与等权平局/有限浮动区间（`"[50, 350]"`），并导出带 `[AMBIGUOUS]` 标注的 SVG 线框图用于 CI 拦截。

## 工程边界与可复现验证证据

- **明确不做**：不重复实现 Cassowary 底层求解器（完全复用 `sgy1023-crt/cassowary@0.2.1`）；不覆盖嵌套子视图递归坐标、非线性/整数规划，不耦合特定 DOM/GUI 渲染引擎。
- **跨后端测试与形式化性质验证**：四后端（`wasm-gc`/`wasm`/`js`/`native`）全量测试 **23/23 PASS**（21 项库/性质/端到端测试 + 2 项 README 文档测试），涵盖 MUS 极小性穷举验证、双侧/半无界判定、`500,000px` 超大有限视口 `[50, 499850]`、极近/极弱/大倍率/跨层唯一最优软约束零误报回归及等权/多层平局精确最优面区间（`v0.2.2` CI：https://github.com/matrix486/moonkiwi/actions/runs/51211278340 ）。
- **独立外部参考对照与 CLI JSON 契约验证**：`scripts/vfl_oracle.mjs` 对照 MIT 开源 `IjzerenHein/autolayout.js`，**8 组**典型 Apple VFL 布局共 **96 项**坐标全部匹配（最大绝对误差 `0.000e+0`），并端到端校验无界、半无界、50 万像素有限视口、4 组唯一最优软约束回归与多层平局的 CLI JSON 输出。
- **Mooncakes 公网消费验证**：`matrix486/moonkiwi@0.2.2` 已发布至 `mooncakes.io`（`deps: sgy1023-crt/cassowary@0.2.1`，`Apache-2.0`，42 文件），在独立目录执行 `moon add matrix486/moonkiwi@0.2.2` 完成四后端公网消费测试（**4/4 PASS**）。
