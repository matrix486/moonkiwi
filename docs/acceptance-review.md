# 验收准备复核 (`docs/acceptance-review.md`)

- **材料日期**：2026-12-13（初审许可整改复核更新）
- **适用赛期**：2026 年 12 月 MoonBit 开源大赛-十二月黑客松
- **项目与版本**：`MoonKiwi` (`matrix486/moonkiwi@0.1.1`)
- **目标账号与仓库**：`matrix486` / https://github.com/matrix486/moonkiwi （默认分支：`main`，`v0.1.1` 包代码冻结 SHA：`939f7131a8f42c22c3a9141a9ec9b828549b6cf4`）

## 初审驳回整改记录（2026-12-13）

- **初审驳回原因**：`solver/solver.mbt`、`solver/row.mbt` 与上游 Kiwi 1.4.9 存在跨语言改写对应，原仓库仅列上游名与 `BSD-3-Clause` 名称，未完整保留上游 Nucleic 版权声明、BSD 条件与免责声明原文。
- **已完成整改**：
  1. 原样保留官方 Kiwi 1.4.9 许可全文于 [LICENSES/LICENSE-KIWI-BSD-3-Clause.txt](../LICENSES/LICENSE-KIWI-BSD-3-Clause.txt)；
  2. 新增根 [NOTICE](../NOTICE) 并重写 [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md)，原文嵌入 Nucleic 版权声明、BSD-3-Clause 三条条件与免责声明，并逐文件标明跨语言移植范围（`solver/row.mbt`、`solver/solver.mbt`、Kiwi 衍生核心类型 `core/types.mbt`）与本项目自有 Apache-2.0 原创模块（`layout/`、`scene/`、`cmd/moonkiwi/`）；
  3. 在 `solver/row.mbt`、`solver/solver.mbt`、`core/types.mbt` 文件顶部添加标准 Nucleic 版权与 BSD-3-Clause 保留声明头；
  4. 推送至 `main` 跑通三平台公开 CI（`939f713`），并递增发布 `matrix486/moonkiwi@0.1.1` 及 Release `v0.1.1`，公网 `moon add` 核实包内完整携带全部许可文件。

## 总体状态

- **工程开发与技术自查**：已完成（四后端库测试 22/22 PASS，外部 `kiwisolver 1.4.9` 30/30 差分验证 PASS）
- **开源许可与分发权利合规**：已完成整改（GitHub 公开源码与 Mooncakes `0.1.1` 包归档均已原文保留上游 Nucleic BSD-3-Clause 版权、条件与免责声明）
- **公开托管与 CI**：已完成（公开仓库、GitHub Release `v0.1.1`、三平台×四后端 CI 全部通过）
- **Mooncakes 发布与公网消费**：已完成（`matrix486/moonkiwi@0.1.1` 已发布，公网 `moon add` 四后端独立消费测试 3/3 PASS）
- **官方复审提交**：待参赛者在截止时间前修改报名表并重新提交（官方结果以组委会复审邮件为准）

## 证据核对表

| 要求项 | 依据文件 / 链接 / 命令 | 实际结果 | 未完成项 |
|---|---|---|---|
| 纯 MoonBit 核心实现 | `core/`、`solver/`、`layout/`、`scene/`、`moonkiwi.mbt` | 零 FFI，仅依赖 `moonbitlang/core` | 无 |
| 真实开发历史（≥10 次有效提交） | https://github.com/matrix486/moonkiwi/commits/main | 19 次按模块真实提交，全部归属 `matrix486` | 无 |
| 开源许可与上游再分发合规 | `LICENSE`、`NOTICE`、`LICENSES/LICENSE-KIWI-BSD-3-Clause.txt`、`THIRD_PARTY_NOTICES.md`、`solver/*.mbt` 头部 | 自有部分 Apache-2.0；移植部分完整原文保留 Nucleic 版权、BSD-3-Clause 条件与免责声明 | 无 |
| 格式与零警告检查 | `moon fmt --check`、`moon check --deny-warn` | PASS（本地与公开 CI 均通过） | 无 |
| 核心测试与文档测试 | 四后端 `moon test` | `wasm-gc` / `wasm` / `js` / `native` 均 **22 / 22 PASS** | 无 |
| 独立参考工具对照 | `python scripts/diff_oracle.py` | **30 / 30** 场景匹配 `kiwisolver 1.4.9`（446 次求值） | 无 |
| 公开 CI（`v0.1.1`） | https://github.com/matrix486/moonkiwi/actions/runs/49083892368 | `ubuntu-latest` / `macos-latest` / `windows-latest` 全绿通过 | 无 |
| Mooncakes 发包与公网消费 | https://mooncakes.io/docs/matrix486/moonkiwi@0.1.1 | `200 OK` 发布（37 文件含全套许可），公网 `moon add` 四后端消费测试各 **3 / 3 PASS** | 无 |
| GitHub Release | https://github.com/matrix486/moonkiwi/releases/tag/v0.1.1 | 已发布，指向冻结 SHA `939f713` | 无 |
