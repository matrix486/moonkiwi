# 测试与独立对照验证记录 (`docs/test-evidence/verification-summary.md`)

- **核验日期**：2026-11-30
- **工具链版本**：`moon 0.1.20261126 (ccd306a)` / `moonc v1.0.0-rc1+3c0520448` / `moonrun 0.1.20261126`
- **本地环境**：Windows x64，Python 3.13.0，`kiwisolver 1.4.9`（上游 `nucleic/kiwi` 官方 C++ 绑定），Node.js `v22.15.0`

## 1. 格式、静态检查与四后端测试矩阵

| 检查项 | 命令 | 结果 |
|---|---|---|
| 格式检查 | `moon fmt --check` | PASS |
| 静态检查（零警告） | `moon check --deny-warn` | PASS |
| `wasm-gc` 后端测试（含 `README.mbt.md` 文档测试） | `moon test --target wasm-gc` | **22 / 22 PASS** |
| `wasm` 后端测试（含 `README.mbt.md` 文档测试） | `moon test --target wasm` | **22 / 22 PASS** |
| `js` 后端测试（含 `README.mbt.md` 文档测试） | `moon test --target js` | **22 / 22 PASS** |
| `native` 后端测试（含 `README.mbt.md` 文档测试） | `moon test --target native` | **22 / 22 PASS** |
| CLI 演示与基准 | `moon run cmd/moonkiwi -- demo` & `bench 500` | PASS（`checksum=179264`，27 条约束） |

## 2. 独立外部 Oracle 差分验证（`kiwisolver 1.4.9`）

- **脚本**：`scripts/diff_oracle.py`
- **样本构成**：5 组固定业务/边界场景（含不可满足约束检测）+ 25 组固定随机种子（`seed=20261130`）生成的多步增量编辑线性规划场景（合成数据）
- **实测结果**：
  - `ORACLE PASS: 30/30 scenes matched kiwisolver 1.4.9 (446 variable evaluations, max_fixed_var_err=0.000e+00, max_obj_err=2.559e-07)`
  - 所有 30 组场景的硬约束零违背，所有固定场景变量解误差为 `0.000e+00`，所有随机多步场景的最优目标函数值误差上限为 `2.559e-07`。

## 3. 本地打包归档与独立消费者验证

- `moon package --list` 生成 `_build/publish/matrix486-moonkiwi-0.1.0.zip`，包含 **35** 个公开分发文件（零 warning；已排除 `.git`、`.github`、`scripts`、`release-local` 与 `submission-proposal.md`）。
- 在隔离目录 `release-local/consumer-smoke` 中解压该 zip 归档并作为外部依赖导入：
  - `moon check --deny-warn`：PASS
  - `moon test --target wasm-gc`：**23 / 23 PASS**
  - `moon test --target js`：**23 / 23 PASS**
