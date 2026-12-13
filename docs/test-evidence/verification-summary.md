# 测试与独立对照验证记录 (`docs/test-evidence/verification-summary.md`)

- **核验日期**：2026-12-13（`v0.1.2` 全公开 API 与动态删除差分测试更新）
- **工具链版本**：`moon 0.1.20261126 (ccd306a)` / `moonc v1.0.0-rc1+3c0520448` / `moonrun 0.1.20261126`
- **本地环境**：Windows x64，Python 3.13.0，`kiwisolver 1.4.9`（上游 `nucleic/kiwi` 官方 C++ 绑定），Node.js `v22.15.0`

## 1. 格式、静态检查与四后端测试矩阵

> 计数口径说明：总计 **27** 项测试 = **25** 项库内单元/场景/边界/黄金测试 + **2** 项 `README.mbt.md` 文档测试（均独立于公网注册表消费者测试计数）。

| 检查项 | 命令 | 结果 |
|---|---|---|
| 格式检查 | `moon fmt --check` | PASS |
| 静态检查（零警告） | `moon check --deny-warn` | PASS |
| `wasm-gc` 后端测试 | `moon test --target wasm-gc` | **27 / 27 PASS** |
| `wasm` 后端测试 | `moon test --target wasm` | **27 / 27 PASS** |
| `js` 后端测试 | `moon test --target js` | **27 / 27 PASS** |
| `native` 后端测试 | `moon test --target native` | **27 / 27 PASS** |
| CLI 演示与基准 | `moon run cmd/moonkiwi -- demo` & `bench 500` | PASS（`checksum=179264`，27 条约束） |

## 2. 独立外部 Oracle 差分验证（`kiwisolver 1.4.9`）

- **脚本**：`scripts/diff_oracle.py`
- **样本构成**：6 组固定业务/动态删约束/边界冲突场景（含冗余硬等式删除、硬不等式删除、编辑变量删除、不可满足冲突检测）+ 44 组固定随机种子（`seed=20261213`）生成的多步动态增删线性规划场景（合成数据）
- **实测结果**：
  - `ORACLE PASS: 50/50 scenes matched kiwisolver 1.4.9 (860 variable evaluations, max_fixed_var_err=0.000e+00, max_obj_err=1.192e-07)`
  - 所有 50 组场景的硬约束零违背，所有固定场景变量解误差为 `0.000e+00`，所有随机多步动态增删场景的最优目标函数值误差上限为 `1.192e-07`。

## 3. 打包归档与分发卫生核查

- `moon package --list` 生成 `_build/publish/matrix486-moonkiwi-0.1.2.zip`，包含 **37** 个公开分发文件（含 `LICENSE`、`NOTICE`、`THIRD_PARTY_NOTICES.md`、`LICENSES/LICENSE-KIWI-BSD-3-Clause.txt`），零警告；`moon publish --dry-run` 返回 `202 Accepted`。
- 独立公网注册表消费者验证记录见 [docs/release.md](../release.md)（与本表库测试计数严格分开统计）。
