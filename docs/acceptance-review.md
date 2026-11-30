# 验收准备复核 (`docs/acceptance-review.md`)

- **材料日期**：2026-11-30
- **适用赛期**：2026 年 11 月 / 12 月 MoonBit 月度黑客松（注：工作区章程 PDF 为 9 月版，当期报名入口、截止时间与提交次数限制需在正式填表前以赛事群最新公告复核）
- **项目与版本**：`MoonKiwi` (`matrix486/moonkiwi@0.1.0`)
- **目标账号与仓库**：`matrix486` / https://github.com/matrix486/moonkiwi （默认分支：`main`，包代码冻结 SHA：`b7a7bf498af16763c4e64e959f8105c70469ebf2`）

## 总体状态

- **工程开发与技术自查**：已完成（四后端库测试 22/22 PASS，外部 `kiwisolver 1.4.9` 30/30 差分验证 PASS）
- **公开托管与 CI**：已完成（公开仓库、GitHub Release `v0.1.0`、三平台×四后端 CI 全部通过）
- **Mooncakes 发布与公网消费**：已完成（`matrix486/moonkiwi@0.1.0` 已发布，公网 `moon add` 四后端独立消费测试 3/3 PASS）
- **初审/验收申报书**：已完稿（[submission-proposal.md](../submission-proposal.md)，一页 Markdown 内）
- **官方报名与审核**：尚未提交（需参赛者本人按当期赛事群入口填表提交，官方结果以赛事方为准）

## 证据核对表

| 要求项 | 依据文件 / 链接 / 命令 | 实际结果 | 未完成项 |
|---|---|---|---|
| 纯 MoonBit 核心实现 | `core/`、`solver/`、`layout/`、`scene/`、`moonkiwi.mbt` | 零 FFI，仅依赖 `moonbitlang/core`（2,157 行实现 + 569 行测试） | 无 |
| 真实开发历史（≥10 次有效提交） | https://github.com/matrix486/moonkiwi/commits/main | 17 次按模块真实提交，全部归属 `matrix486` | 无 |
| 格式与零警告检查 | `moon fmt --check`、`moon check --deny-warn` | PASS（本地与公开 CI 均通过） | 无 |
| 核心测试与文档测试 | 四后端 `moon test` | `wasm-gc` / `wasm` / `js` / `native` 均 **22 / 22 PASS** | 无 |
| 独立参考工具对照 | `python scripts/diff_oracle.py` | **30 / 30** 场景匹配 `kiwisolver 1.4.9`（446 次求值） | 无 |
| CLI 可运行示例 | `moon run cmd/moonkiwi -- demo / solve / check / bench` | 本地与公开 CI 均正常运行 | 无 |
| 公开 CI | https://github.com/matrix486/moonkiwi/actions/runs/46448390732 | `ubuntu-latest` / `macos-latest` / `windows-latest` 全绿通过 | 无 |
| Mooncakes 发包与公网消费 | https://mooncakes.io/docs/matrix486/moonkiwi@0.1.0 | `200 OK` 发布，公网 `moon add` 四后端消费测试各 **3 / 3 PASS** | 无 |
| GitHub Release | https://github.com/matrix486/moonkiwi/releases/tag/v0.1.0 | 已发布，指向冻结 SHA `b7a7bf4` | 无 |
| 开源许可与上游声明 | `LICENSE` (Apache-2.0)、`THIRD_PARTY_NOTICES.md` | 已完备，注明 `nucleic/kiwi` v1.4.9 (BSD-3-Clause) | 无 |

## 本期真实新增贡献与范围边界

- **贡献**：从零用 MoonBit 编写 Cassowary 双单纯形求解器、修复上游 `UnsatisfiableConstraint` 失败后 Tableau 未回滚的问题、构建 2D 盒模型约束布局 API、声明式 JSON 场景引擎及跨后端 CLI。
- **不支持范围**：不支持非线性约束与整数规划（MILP），不包含具体图形/DOM/终端渲染后端。

## 剩余人工操作

1. 按赛事群当期（11 月 / 12 月）官方公告核对报名入口与截止时间，手动填写个人信息并提交 `submission-proposal.md`。
2. 提醒：`matrix486` 账号请按 GitHub 页面提示在 2026 年 12 月 8 日前开启双因素身份验证（2FA）。
