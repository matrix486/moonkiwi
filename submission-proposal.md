# MoonKiwi 项目申报书

- **项目名称**：MoonKiwi — 基于 `sgy1023-crt/cassowary` 的 Apple AutoLayout VFL 编译器、响应式布局与约束冲突/歧义诊断引擎
- **项目类型与方向**：生态上层原创扩展 / 声明式约束布局编译与可诊断工具链（纯 MoonBit、零 FFI，跨 `wasm-gc`/`wasm`/`js`/`native` 全后端可用）
- **复用底座与开源许可**：本项目在 `moon.mod` 中直接依赖社区已有求解器 `sgy1023-crt/cassowary@0.2.1`（BSD-3-Clause），**不再包含任何重复实现的 Cassowary 求解器代码**。本仓库全部源码为原创 `Apache-2.0` 许可（[LICENSE](LICENSE)，外部依赖边界见 [NOTICE](NOTICE) 与 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)）。
- **参赛者 GitHub ID**：`matrix486`
- **GitHub 仓库链接**：https://github.com/matrix486/moonkiwi （公开仓库，默认分支 `main`，含 23 次真实提交）
- **Mooncakes 包页面**：https://mooncakes.io/docs/matrix486/moonkiwi@0.2.0 （Release: https://github.com/matrix486/moonkiwi/releases/tag/v0.2.0 ）

## 与 `sgy1023-crt/cassowary` 的本质差异与生态查重

针对此前初审关于核心求解器重合的反馈，本项目在 `v0.2.0` 中彻底删除了原有自研求解器，直接复用 `sgy1023-crt/cassowary@0.2.1` 作为底层数值求解底座，并基于本机 `mooncakes.io` 官方 Git 索引全部 **4,650** 个非撤回包与 GitHub `language:MoonBit` 全量检索确认了 4 项生态 **0 重合**的上层实质增量：

1. **Apple AutoLayout VFL 编译器 (`vfl/`)**：`sgy1023-crt/cassowary` 仅提供手工拼装线性方程的低层 API；本项目实现完整 VFL 词法/递归下降语法解析器、带字节跨度的错误诊断、`1..1000` 优先级映射及溯源 IR 编译（支持 `H:`/`V:`/`HV:`、超视图边界、Metric、复合谓词、倍率约束与对齐选项）。
2. **AutoLayout 语义与响应式断点引擎 (`autolayout/`)**：实现 Apple UIKit 风格的 `intrinsic_width`/`intrinsic_height` 固有尺寸、`Content Hugging` 与 `Compression Resistance` 竞争约束，以及多视口宽度下的 `BreakpointRule` 自动断点切换。
3. **MUS 冲突最小核与欠约束歧义探测 (`diagnose/`)**：针对底层求解器冲突时仅抛错、欠约束时静默返回任意解的痛点，原创实现 Deletion-based 不可约冲突最小核（MUS/IIS）隔离（精确定位到原始 VFL 源码片段与字节范围，并按最小松弛违背排序给出修复建议）及双向弱扰动 `[min_feasible, max_feasible]` 欠约束自由度区间探测。
4. **自包含 SVG 线框与诊断可视化 + 声明式 JSON/CLI (`svg/`, `scene/`, `cmd/moonkiwi/`)**：将求解布局、欠约束 `[AMBIGUOUS]` 虚线高亮与红色 MUS 冲突诊断卡直接导出为自包含 SVG，提供全后端命令行与 JSON 接口。

## 预期使用场景（3 个完整端到端场景）

1. **多视口响应式表单/工作台布局编译**：输入 Apple VFL 规则、控件固有尺寸（如标签高 Hugging、输入框低 Compression）及移动/桌面视口断点规则；引擎按视口宽度切换断点并下沉至 `sgy1023-crt/cassowary` 求解，输出精确像素矩形。
2. **过约束 VFL 布局的自动化冲突定位与最小修复**：当团队维护的数十条约束发生不可满足冲突时，调用 `diagnose_layout` 自动剔除所有无关约束，提取极小不可满足核心（MUS）对应的原始 VFL 语句，并输出按最小松弛量排序的修复建议。
3. **欠约束歧义静态审计与 CI 视觉线框输出**：对可满足布局执行歧义区间扫描，识别可在 `[min, max]` 区间漂移的未锁定控件，经 CLI（`moonkiwi vfl` / `svg-json`）或 WASM 直接输出带 `[AMBIGUOUS]` 标注的 SVG 线框图用于设计验收。

## 工程边界与可复现验证证据

- **明确不做**：不重复实现 Cassowary 底层求解器（完全依赖 `sgy1023-crt/cassowary@0.2.1`）；不覆盖嵌套子视图递归坐标、非线性/整数规划，不耦合特定 DOM/GUI 渲染引擎。
- **跨平台与跨后端验证**：公开 CI 三平台（`ubuntu-latest`/`macos-latest`/`windows-latest`）× 四后端（`wasm-gc`/`wasm`/`js`/`native`）全绿通过（`18/18 PASS` = 16 项库/性质测试 + 2 项 README 文档测试，CI：https://github.com/matrix486/moonkiwi/actions/runs/50817838791 ）。
- **独立外部参考对照与形式化性质验证**：独立脚本 `scripts/vfl_oracle.mjs` 对照 MIT 开源 Apple VFL 引擎 `IjzerenHein/autolayout.js`，**8 组**典型 VFL 布局共 **96 项**坐标全部匹配（最大绝对误差 `0.000e+0`）；`diagnose` 性质测试穷举验证了 `MUS` 不可约极小性（移除任意单条约束均恢复可满足）与精确歧义区间。
- **Mooncakes 公网消费验证**：`matrix486/moonkiwi@0.2.0` 已发布至 `mooncakes.io`（`deps: sgy1023-crt/cassowary@0.2.1`，`Apache-2.0`，42 文件），在独立目录执行 `moon add matrix486/moonkiwi@0.2.0` 完成四后端公网消费测试（**3/3 PASS**）。
