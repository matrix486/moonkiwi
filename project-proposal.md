# MoonKiwi 项目方案 (`project-proposal.md`)

- **项目名称**：MoonKiwi
- **项目类型**：算法库移植与 MoonBit 原生工程封装（核心求解器跨语言移植改写自上游 `nucleic/kiwi` v1.4.9，保留完整 `BSD-3-Clause` 版权/条件/免责声明；自有新增模块采用 `Apache-2.0`）
- **定位**：纯 MoonBit 实现的 Cassowary 增量线性约束求解器、2D 盒模型约束布局引擎与 JSON 场景求解工具，零 FFI，跨 `wasm-gc` / `wasm` / `js` / `native` 全后端运行。
- **生态查重记录（2026-11-30）**：在 `mooncakes.io` 与 GitHub 检索 `cassowary`、`kiwi`、`constraint solver`、`autolayout` 等关键词，已检索范围内未发现 MoonBit 同类实现。

## 为什么需要

GUI/TUI 面板布局、图表自动排版、响应式表单与 CAD/设计工具普遍需要增量线性不等式与优先级约束求解（如 Apple AutoLayout、Rust `kasuari`/`ratatui`、Python/C++ `kiwisolver`）。MoonBit 生态目前缺少纯语言、可编译到 WASM/JS/Native 的增量约束求解基础库。

## 目标能力—实现范围—验收方式

| 目标能力 | 上游/标准依据 | 本次实现范围与排除项 | 验收方式 |
|---|---|---|---|
| 线性表达与强度体系 | `nucleic/kiwi` v1.4.9 API 语义 | `Variable`、`Term`、`Expression`、`Constraint`、`Relation`（`Eq`/`Le`/`Ge`）、`Strength`（`REQUIRED`/`STRONG`/`MEDIUM`/`WEAK` 及自定义权重） | 单元测试验证化简、合并同类项与权重截断边界 |
| Cassowary 双单纯形求解器 | `nucleic/kiwi` v1.4.9 & Badros et al. (2001) | `Solver` 维护 Tableau、支持动态增删约束、不可满足约束原子回滚、事务批添加、`EditVariable` 与增量 `suggest_value`、`update_variables`、`dump_summary`；**排除**非线性与整数规划 | 与 Python `kiwisolver 1.4.9` 跑固定及随机多步动态增删用例差分对比（固定场景变量误差 `< 1e-7`，随机场景最优目标值误差 `< 1e-5`） |
| 完整异常与边界语义 | `kiwi` 异常集合 | `UnsatisfiableConstraint`、`DuplicateConstraint`、`UnknownConstraint`、`DuplicateEditVariable`、`UnknownEditVariable`、`BadRequiredStrength`、`InternalSolverError` | 边界用例验证错误返回且失败后求解器状态与变量计数保持一致 |
| 2D 约束布局封装 | AutoLayout / 盒模型布局需求 | `LayoutBox`（`left`/`top`/`right`/`bottom`/`width`/`height`/`center_x`/`center_y`）与对齐、边距、等分、比例、最大/最小尺寸约束辅助；**排除**具体图形渲染后端 | 3 个端到端布局场景测试 + 全公开布局辅助方法单元测试 |
| JSON 场景编解码与 CLI | 跨语言/工具链互操作 | JSON 场景解析、多步增量建议与动态删约束/删编辑变量、结果序列化；`cmd/moonkiwi` 提供 `solve`/`check`/`demo`/`bench`（全后端可运行，错误以结构化 JSON 或 `FAIL:` 输出） | 清洁环境运行示例与 CLI，核对输出 JSON 与校验结果 |

## 模块结构

- `core`：基础数据类型、运算符重载、表达式化简、约束与强度、错误定义
- `solver`：符号管理、稀疏行运算、Tableau、双单纯形优化、原子回滚与增量编辑变量
- `layout`：2D 盒模型约束布局构建器
- `scene`：JSON 场景解析、动态多步求解与结果序列化
- `moonkiwi`（根包）：统一公开门面 API
- `cmd/moonkiwi`：全后端 CLI 可执行入口
