# 验收准备复核 (`docs/acceptance-review.md`)

- **材料日期**：2026-12-13（全量验收自查与 `v0.1.2` 巩固更新）
- **适用赛期**：2026 年 12 月 MoonBit 开源大赛-十二月黑客松
- **项目与版本**：`MoonKiwi` (`matrix486/moonkiwi@0.1.2`)
- **目标账号与仓库**：`matrix486` / https://github.com/matrix486/moonkiwi （默认分支：`main`，`v0.1.2` 包代码冻结 SHA：`9f603e5ff216f2ce58d3c4c0eb4461a407913762`）

## 初审许可驳回整改与全面复查摘要（2026-12-13）

1. **许可与上游分发权利整改（`v0.1.1` → `v0.1.2`）**：
   - 原样保留官方 Kiwi 1.4.9 Modified BSD 全文于 [LICENSES/LICENSE-KIWI-BSD-3-Clause.txt](../LICENSES/LICENSE-KIWI-BSD-3-Clause.txt)；
   - 新增根 [NOTICE](../NOTICE) 并重写 [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md)，原文嵌入 Nucleic 版权、BSD-3-Clause 三条条件与免责声明，并逐文件标明移植范围（`solver/row.mbt`、`solver/solver.mbt`、Kiwi 衍生 `core/types.mbt`）与自有 Apache-2.0 原创模块（`layout/`、`scene/`、`cmd/moonkiwi/`）；
   - 在 `solver/row.mbt`、`solver/solver.mbt`、`core/types.mbt` 顶部加入标准 Nucleic 版权及 BSD-3-Clause 声明头；
   - `moon.mod` 与 Mooncakes 注册表元数据明确声明复合 SPDX 许可 `Apache-2.0 AND BSD-3-Clause`。
2. **终验级工程补强（`v0.1.2`）**：
   - 补齐 `Expression` `Add`/`Sub`/`Neg` 与 `div`、原子变量回滚、事务批添加 `add_constraints`、`has_variable`/`dump_summary` 及 JSON 场景动态删约束/删编辑变量；
   - 补全 `layout` 全部公开辅助方法（`contain`、全部对齐、`aspect_ratio`、`set_max_*`、`remove_constraint`）、硬约束与冗余硬等式删除测试及全部 `SceneError` 变体覆盖（库测试从 22 增至 **27 / 27 PASS**）；
   - 将外部 `kiwisolver 1.4.9` 差分验证扩充至 **50 / 50 场景（860 次求值）**，完整覆盖动态删硬约束与编辑变量；
   - 对齐 `project-proposal.md` 与 `docs/test-evidence/verification-summary.md` 的全部声明口径，严格区分库测试（25 单元 + 2 文档 = 27）与公网独立消费者测试（3）。

## 总体状态

- **工程开发、全公开 API 测试与技术自查**：已完成（四后端 27/27 PASS，外部 `kiwisolver 1.4.9` 50/50 差分 PASS）
- **开源许可与分发权利合规**：已完成（公开 Git 源码与 Mooncakes `0.1.2` 包均完整携带上游 Nucleic BSD-3-Clause 原文，SPDX 元数据 `Apache-2.0 AND BSD-3-Clause`）
- **公开托管与 CI**：已完成（公开仓库、GitHub Release `v0.1.2`、三平台×四后端 CI 全绿通过）
- **Mooncakes 发布与公网消费**：已完成（`matrix486/moonkiwi@0.1.2` 已发布，公网 `moon add` 四后端独立消费测试各 3/3 PASS）
- **官方复审与验收提交**：待参赛者在截止时间前修改报名表并重新提交（官方结果以组委会复审邮件为准）

## 证据核对表

| 要求项 | 依据文件 / 链接 / 命令 | 实际结果 | 未完成项 |
|---|---|---|---|
| 纯 MoonBit 核心实现 | `core/`、`solver/`、`layout/`、`scene/`、`moonkiwi.mbt` | 零 FFI，仅依赖 `moonbitlang/core` | 无 |
| 真实开发历史（≥10 次有效提交） | https://github.com/matrix486/moonkiwi/commits/main | 21 次按模块真实提交，全部归属 `matrix486` | 无 |
| 开源许可与上游再分发合规 | `moon.mod` (`Apache-2.0 AND BSD-3-Clause`)、`LICENSE`、`NOTICE`、`LICENSES/LICENSE-KIWI-BSD-3-Clause.txt`、`THIRD_PARTY_NOTICES.md`、`solver/*.mbt` 头部 | 自有部分 Apache-2.0；移植部分在 Git 源码与发包归档中均原文保留 Nucleic 版权、BSD-3-Clause 条件与免责声明 | 无 |
| 格式与零警告检查 | `moon fmt --check`、`moon check --deny-warn` | PASS（本地与公开 CI 均通过） | 无 |
| 核心测试与文档测试 | 四后端 `moon test` | `wasm-gc` / `wasm` / `js` / `native` 均 **27 / 27 PASS**（25 库测试 + 2 README 文档测试） | 无 |
| 独立参考工具对照 | `python scripts/diff_oracle.py` | **50 / 50** 场景匹配 `kiwisolver 1.4.9`（860 次求值，含动态删约束与编辑变量） | 无 |
| CLI 可运行示例 | `moon run cmd/moonkiwi -- demo / solve / check / bench` | 本地与公开 CI 均正常运行 | 无 |
| 公开 CI（`v0.1.2`） | https://github.com/matrix486/moonkiwi/actions/runs/49086078256 | `ubuntu-latest` / `macos-latest` / `windows-latest` 全绿通过 | 无 |
| Mooncakes 发包与公网消费 | https://mooncakes.io/docs/matrix486/moonkiwi@0.1.2 | `200 OK` 发布（37 文件含全套许可），公网 `moon add` 四后端消费测试各 **3 / 3 PASS** | 无 |
| GitHub Release | https://github.com/matrix486/moonkiwi/releases/tag/v0.1.2 | 已发布，指向冻结 SHA `9f603e5` | 无 |
