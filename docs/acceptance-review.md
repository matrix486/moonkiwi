# 验收准备复核 (`docs/acceptance-review.md`)

- **材料日期**：2026-12-21（`v0.2.0` 架构重构与全量验收复查）
- **适用赛期**：2026 年 12 月 MoonBit 开源大赛-十二月黑客松
- **项目与版本**：`MoonKiwi` (`matrix486/moonkiwi@0.2.0`)
- **目标账号与仓库**：`matrix486` / https://github.com/matrix486/moonkiwi （默认分支：`main`，`v0.2.0` 包代码冻结 SHA：`62cd8b5d87396965c50cd1f6279feb8f735dd1ad`）

## 初审重合驳回整改与生态查重核验摘要（2026-12-21）

1. **驳回原因核实**：
   - 组委会指出早期 `v0.1.x` 的核心增量约束求解器与已有社区包 `sgy1023-crt/cassowary`（2026-09-30 发布）重合。
   - 经对本机 `moon update` 拉取的 `mooncakes.io` 官方 Git 索引全部 **4,650** 个非撤回包与 GitHub `language:MoonBit` 全量检索核实：底层 Cassowary 求解器确实已有 `sgy1023-crt/cassowary@0.2.1`；而上层 **VFL 编译器**（0 包）、**AutoLayout 固有尺寸/Hugging/Compression 与多视口断点引擎**（0 包）、**MUS 冲突最小核隔离与欠约束歧义区间诊断**（0 包）及 **SVG 布局诊断可视化**（0 包）在生态中完全空白。
2. **`v0.2.0` 彻底重构整改**：
   - **消除底层重合**：彻底删除自研 `core/`、`solver/`、`layout/` 与上游 Kiwi 改写文件，在 `moon.mod` 中直接声明运行时依赖 `sgy1023-crt/cassowary@0.2.1`（零重复求解器代码）；
   - **聚焦实质原创增量**：全新实现 `vfl/`（Apple VFL 词法/语法解析、优先级映射与溯源 IR 编译）、`autolayout/`（固有尺寸、`Hugging`/`Compression Resistance` 竞争与 `BreakpointRule` 响应式断点切换）、`diagnose/`（Deletion-based MUS 冲突最小核、最小松弛修复建议与双向弱扰动 `[min_feasible, max_feasible]` 歧义区间探测）、`svg/`（带 `[AMBIGUOUS]` 虚线与红色 MUS 诊断卡的自包含 SVG 渲染）、`scene/`（声明式 JSON 引擎）与 `cmd/moonkiwi/` CLI；
   - **许可与合规简化为纯原创 `Apache-2.0`**：仓库不再分发任何上游 Kiwi 改写源码，`moon.mod` 与 Mooncakes 注册表许可均为 `Apache-2.0`，运行时外部依赖 `sgy1023-crt/cassowary@0.2.1`（BSD-3-Clause）与独立测试对照工具说明清晰记录于 `NOTICE` 与 `THIRD_PARTY_NOTICES.md`。
   - **同步记录历史许可整改（2026-12-13）**：早期 `v0.1.1`/`v0.1.2` 的上游 Kiwi BSD-3-Clause 许可合规整改已归档在 `docs/release.md` 历史版本记录中。

## 总体状态

- **生态差异化与底层复用**：已完成（全量 4,650 包索引核查零重合；直接依赖 `sgy1023-crt/cassowary@0.2.1`）
- **工程开发、性质测试与外部对照**：已完成（四后端 `18/18 PASS`，`autolayout.js` VFL 对照 `8/8` 布局 96 项坐标最大误差 `0.000e+0`，MUS 极小性穷举验证通过）
- **开源许可与分发权利合规**：已完成（自有源码纯 `Apache-2.0`，`LICENSE`/`NOTICE`/`THIRD_PARTY_NOTICES.md` 齐全且无敏感路径泄露）
- **公开托管、CI 与 Mooncakes 公网消费**：已完成（GitHub Release `v0.2.0`、三平台×四后端 CI 全绿、`matrix486/moonkiwi@0.2.0` 已发布且公网 `moon add` 四后端独立消费测试各 `3/3 PASS`）
- **官方复审与验收提交**：待参赛者在报名截止时间前更新报名表与申报材料并重新提交（官方结果以组委会复审邮件为准）

## 证据核对表

| 要求项 | 依据文件 / 链接 / 命令 | 实际结果 | 未完成项 |
|---|---|---|---|
| 生态零重合与复用现有底座 | `moon.mod` (`import { "sgy1023-crt/cassowary@0.2.1" }`)、`vfl/`、`autolayout/`、`diagnose/`、`svg/`、`scene/` | 零自研 Cassowary 求解器重复；4,650 个 Mooncakes 包全量索引核实 VFL/AutoLayout/MUS/歧义/SVG 均 0 重合 | 无 |
| 纯 MoonBit 核心实现（零 FFI） | 全部 `.mbt` 源码 | 纯 MoonBit，仅依赖 `moonbitlang/core` 与 `sgy1023-crt/cassowary@0.2.1` | 无 |
| 真实开发历史（≥10 次有效提交） | https://github.com/matrix486/moonkiwi/commits/main | 23 次真实提交，全部归属 `matrix486` | 无 |
| 开源许可合规 | `moon.mod` (`Apache-2.0`)、`LICENSE`、`NOTICE`、`THIRD_PARTY_NOTICES.md` | 仓库全部源码为原创 `Apache-2.0`，外部传递依赖边界清晰声明 | 无 |
| 格式与零警告检查 | `moon fmt --check`、`moon check --deny-warn` | PASS（本地与公开 CI 均通过） | 无 |
| 库测试、形式化性质与文档测试 | 四后端 `moon test` | `wasm-gc` / `wasm` / `js` / `native` 均 **18 / 18 PASS**（16 项库/性质/端到端测试 + 2 项 README 文档测试） | 无 |
| 独立外部 VFL 参考对照 | `node scripts/vfl_oracle.mjs`（对照 `IjzerenHein/autolayout.js`） | **8 / 8** Apple VFL 布局、**96** 项坐标全部匹配，最大误差 `0.000e+0` | 无 |
| CLI 可运行示例 | `moon run cmd/moonkiwi -- demo / vfl / solve-json / svg-json` | 本地与公开 CI 均正常运行 | 无 |
| 公开 CI（`v0.2.0`） | https://github.com/matrix486/moonkiwi/actions/runs/50817838791 | `ubuntu-latest` / `macos-latest` / `windows-latest` × 四后端全绿通过 | 无 |
| Mooncakes 发包与公网消费 | https://mooncakes.io/docs/matrix486/moonkiwi@0.2.0 | `200 OK` 发布（42 文件，传递拉取 `sgy1023-crt/cassowary@0.2.1`），公网 `moon add` 四后端消费测试各 **3 / 3 PASS** | 无 |
| GitHub Release | https://github.com/matrix486/moonkiwi/releases/tag/v0.2.0 | 已发布，指向冻结 SHA `62cd8b5` | 无 |
