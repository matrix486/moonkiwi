# 验收准备复核 (`docs/acceptance-review.md`)

- **材料日期**：2026-11-30
- **适用赛期**：2026 年 11 月 / 12 月 MoonBit 月度黑客松（注：工作区章程 PDF 为 9 月版，当期报名入口、截止时间与提交次数限制需在正式填表前以赛事群最新公告复核）
- **项目与版本**：`MoonKiwi` (`matrix486/moonkiwi@0.1.0`)
- **目标账号与仓库**：`matrix486` / https://github.com/matrix486/moonkiwi （默认分支：`main`）

## 总体状态

- **本地工程开发与技术自查**：已完成（四后端测试、外部 `kiwisolver 1.4.9` 差分验证、本地打包与独立消费者验证均通过）
- **初审申报草稿**：已准备（`submission-proposal.md`，一页 Markdown 内，待补填最终仓库链接与个人报名信息）
- **公开托管 / 远端 CI / Mooncakes 发包**：待用户指定 GitHub 与 Mooncakes 账号并授权后执行
- **官方报名与审核**：尚未提交

## 证据核对表

| 要求项 | 依据文件 / 命令 | 实际结果 | 未完成项 |
|---|---|---|---|
| 纯 MoonBit 核心实现 | `core/`、`solver/`、`layout/`、`scene/`、`moonkiwi.mbt` | 零 FFI，仅依赖 `moonbitlang/core` | 无 |
| 真实开发历史（≥10 次有效提交） | `git log --oneline` | 11+ 次按模块真实提交，无空提交/重复提交 | 推送前核对提交身份 |
| 格式与零警告检查 | `moon fmt --check`、`moon check --deny-warn` | PASS | 无 |
| 核心测试与文档测试 | `moon test`（四后端） | `wasm-gc` 22/22 PASS，`wasm`/`js`/`native` 20/20 PASS | 无 |
| 独立参考工具对照 | `python scripts/diff_oracle.py` | 30/30 场景匹配 `kiwisolver 1.4.9`（446 次求值） | 无 |
| CLI 可运行示例 | `moon run cmd/moonkiwi -- demo / solve / check / bench` | 均正常运行 | 无 |
| 本地打包与消费验证 | `moon package --list` + `release-local/consumer-smoke` | 32 文件归档，消费测试 23/23 PASS | 正式 namespace 发包后做公网 `moon add` 消费验证 |
| 开源许可与上游声明 | `LICENSE` (Apache-2.0)、`THIRD_PARTY_NOTICES.md` | 已完备，注明 `nucleic/kiwi` v1.4.9 (BSD-3-Clause) | 无 |
| 公开 CI | `.github/workflows/ci.yml` | 配置已就绪（三平台 × 四后端） | 推送至公开仓库后确认远端 CI 全绿 |

## 本期真实新增贡献与范围边界

- **贡献**：从零用 MoonBit 编写 Cassowary 双单纯形求解器、修复上游 `UnsatisfiableConstraint` 失败后 Tableau 未回滚的问题、构建 2D 盒模型约束布局 API、声明式 JSON 场景引擎及跨后端 CLI。
- **不支持范围**：不支持非线性约束与整数规划（MILP），不包含具体图形/DOM/终端渲染后端。

## 剩余人工操作

1. 指定目标 GitHub 账号/仓库名及 Mooncakes 账号/namespace，更新 `moon.mod`、`README` 与申报书中的占位链接。
2. 核对当期赛事群正式报名入口与截止时间，手动填写个人报名信息并提交申报表。
