# MoonKiwi 项目申报书

- **项目名称**：MoonKiwi — 纯 MoonBit Cassowary 增量线性约束求解器与 2D 约束布局库
- **项目方向与通用性**：基础算法库 / 约束求解与布局基础设施（通用纯逻辑库，零 FFI，跨 `wasm-gc`/`wasm`/`js`/`native` 全后端可用）
- **项目分类**：移植项目（`solver/` 与 `core/` 核心求解算法跨语言移植改写自上游 Kiwi 1.4.9，并原创扩展 2D 布局、动态 JSON 场景与 CLI 层）
- **上游参考与许可合规**：[`nucleic/kiwi`](https://github.com/nucleic/kiwi)（v1.4.9，`Copyright (c) 2013-2025, Nucleic Development Team`，Modified BSD / `BSD-3-Clause`）。本项目 `moon.mod` SPDX 声明为 `Apache-2.0 AND BSD-3-Clause`：自有新增代码采用 Apache-2.0（[LICENSE](LICENSE)）；移植改写部分已在公开源码与发布包中完整原文保留上游 Nucleic 版权声明、BSD-3-Clause 再分发条件与免责声明（见 [LICENSES/LICENSE-KIWI-BSD-3-Clause.txt](LICENSES/LICENSE-KIWI-BSD-3-Clause.txt)、[NOTICE](NOTICE)、[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 及 `solver/row.mbt`、`solver/solver.mbt`、`core/types.mbt` 源码头）。
- **参赛者 GitHub ID**：`matrix486`
- **GitHub 仓库链接**：https://github.com/matrix486/moonkiwi （公开仓库，默认分支 `main`，含 21 次有效 commits）
- **Mooncakes 包页面**：https://mooncakes.io/docs/matrix486/moonkiwi@0.1.2 （Release: https://github.com/matrix486/moonkiwi/releases/tag/v0.1.2 ）

## 项目简介与生态定位

在 UI/TUI 面板排版、图表自动布局和交互式拖拽场景中，开发者常需要带优先级的线性不等式增量求解能力（如 Apple AutoLayout、Python/C++ `kiwisolver`、Rust `kasuari`）。截至 2026-11-30，在 `mooncakes.io` 与 GitHub 检索范围内，MoonBit 生态尚无 Cassowary/Kiwi 增量约束求解库。MoonKiwi 将成熟的双单纯形增量求解算法移植到 MoonBit，并针对上游 `UnsatisfiableConstraint` 失败后可能污染内部 Tableau 状态的问题实现了原子回滚与事务批约束，填补 MoonBit 在通用约束求解与声明式布局底座上的缺口。

## 预期使用场景（3 个完整场景）

1. **响应式多栏 IDE/Web 面板布局**：输入窗口宽高（作为 `EditVariable`）与侧边栏、编辑区、属性栏的最小宽度和不同优先级偏好宽度；窗口缩放时通过 `suggest_value` 增量重算，优先压缩低优先级栏位，输出各面板精确 `Rect` 坐标。
2. **TUI 分屏拖拽与边界钳制**：终端应用输入屏幕尺寸与各分屏最小列宽，用户拖动分隔条时将目标位置传入 `suggest_value`；求解器实时保持所有硬约束（不越界、不小于最小宽度）并输出更新后的分屏几何。
3. **跨语言动态 JSON 约束场景校验与批处理**：前端或配置工具导出包含变量、线性约束、多步建议及动态删除约束/编辑变量的 JSON，经由 `moonkiwi solve/check` CLI 或 WASM 模块完成求解与不可满足校验，输出结构化 JSON 结果。

## 核心功能与工程边界

- **已实现**：
  - `core`：变量、线性表达式（含 `Add`/`Sub`/`Neg` 与 `div`）、`==`/`<=`/`>=` 约束、强度分级（`REQUIRED`/`STRONG`/`MEDIUM`/`WEAK` 与自定义权重）及完整错误枚举。
  - `solver`：稀疏 Tableau 行代数、Cassowary 双单纯形 `Solver`、动态增删约束、基于 `errdefer` 的事务批约束 `add_constraints`、`EditVariable` 增量 `suggest_value`、不可满足约束原子回滚及 `dump_summary` 诊断。
  - `layout`：2D `LayoutBox` 与 `LayoutSystem`（`hstack`/`vstack`/`contain`/六向对齐/等宽等高/最小最大尺寸/纵横比）。
  - `scene` & `cmd/moonkiwi`：JSON 场景解析与动态多步求解序列化、`demo`/`solve`/`check`/`bench` 全后端 CLI。
- **明确不做**：不涉及非线性约束与整数规划（MILP）；不耦合特定图形、DOM 或终端渲染引擎。

## 实现路径与验证证据

核心采用稀疏 `Map[Symbol, Double]` Tableau 与双单纯形增量优化，纯 MoonBit 编写、零 FFI。已通过公开 CI 三平台（`ubuntu-latest`/`macos-latest`/`windows-latest`）× 四后端（`wasm-gc`/`wasm`/`js`/`native`）全量测试（库与文档测试 **27/27 PASS**，CI 记录：https://github.com/matrix486/moonkiwi/actions/runs/49086078256 ），并使用上游 Python `kiwisolver 1.4.9` 对 **50 组**固定、动态删硬约束/编辑变量及随机多步场景（**860 次**变量求值）完成差分验证（固定场景误差 `0.000e+00`，随机场景目标值最大误差 `1.192e-07`）。`matrix486/moonkiwi@0.1.2` 已发布至 `mooncakes.io`，并在独立目录通过 `moon add` 完成四后端公网消费验证（**3/3 PASS**，并核验归档内含全套上游许可原文）。
