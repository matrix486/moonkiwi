# 构建与发布清单 (`docs/release.md`)

## 最新版本：`v0.1.1` (`matrix486/moonkiwi@0.1.1`) — 许可合规整改版

- **当前状态**：GitHub 与 Mooncakes 均已正式发布（`MoonKiwi v0.1.1` / `matrix486/moonkiwi@0.1.1`）
- **模块名与版本**：`matrix486/moonkiwi@0.1.1`（Mooncakes checksum: `2bdff434cc8179dfad20ff8c647e379522d56ae67ae3ee3a7e787aa928b95dbb`）
- **包代码冻结提交 SHA**：`939f7131a8f42c22c3a9141a9ec9b828549b6cf4`（对应 GitHub Tag/Release `v0.1.1` 与 Mooncakes `0.1.1` 归档源码）
- **变更要点**：针对十二月黑客松初审许可反馈，新增上游 `nucleic/kiwi` v1.4.9 完整 Modified BSD (`BSD-3-Clause`) 原文文件 `LICENSES/LICENSE-KIWI-BSD-3-Clause.txt`、根 `NOTICE`、完整版 `THIRD_PARTY_NOTICES.md` 及 `solver/row.mbt`、`solver/solver.mbt`、`core/types.mbt` 源码版权声明头。
- **工具链版本**：`moon 0.1.20261126` / `moonc v1.0.0-rc1+3c0520448` / `moonrun 0.1.20261126`
- **正式 GitHub 仓库**：https://github.com/matrix486/moonkiwi （默认分支：`main`）
- **GitHub Release (`v0.1.1`)**：https://github.com/matrix486/moonkiwi/releases/tag/v0.1.1
- **Mooncakes 包页面 (`0.1.1`)**：https://mooncakes.io/docs/matrix486/moonkiwi@0.1.1
- **包代码冻结 SHA 公开 CI**：https://github.com/matrix486/moonkiwi/actions/runs/49083892368 （`ubuntu-latest` / `macos-latest` / `windows-latest` 三平台全绿通过）
- **归档文件数**：`moon package --list` 共 **37** 个公开分发文件（含 `LICENSE`、`NOTICE`、`THIRD_PARTY_NOTICES.md`、`LICENSES/LICENSE-KIWI-BSD-3-Clause.txt`），零警告。
- **Mooncakes 公开 Registry 独立消费验证 (`0.1.1`)**：在独立目录 `_build/consumer-checks/registry-0-1-1` 执行 `moon add matrix486/moonkiwi@0.1.1`，核实下载包内上述 4 个许可/声明文件全部存在，四后端通过：
  - `moon check --deny-warn`：**PASS**
  - `moon test --target wasm-gc` / `wasm` / `js` / `native`：各 **3 / 3 PASS**

## 历史版本：`v0.1.0` (`matrix486/moonkiwi@0.1.0`)

- **发布日期**：2026-11-30（已由 `v0.1.1` 替代；保留历史记录）
- **包代码冻结提交 SHA**：`b7a7bf498af16763c4e64e959f8105c70469ebf2`
- **Mooncakes checksum**：`27b72509c0e03386cd8c54d511e29c318beba1fe193cb5b47c18534c12e79c50`（35 个文件）
- **GitHub Release (`v0.1.0`)**：https://github.com/matrix486/moonkiwi/releases/tag/v0.1.0
- **公开 CI**：https://github.com/matrix486/moonkiwi/actions/runs/46448390732
