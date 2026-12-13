# 构建与发布清单 (`docs/release.md`)

## 最新版本：`v0.1.2` (`matrix486/moonkiwi@0.1.2`)

- **当前状态**：GitHub 与 Mooncakes 均已正式发布（`MoonKiwi v0.1.2` / `matrix486/moonkiwi@0.1.2`）
- **模块名与版本**：`matrix486/moonkiwi@0.1.2`（Mooncakes checksum: `014c88d8be8680669b8e860144912dbd7a5a097bd367af5c6e3df789a62f38c4`，注册表 SPDX 许可：`Apache-2.0 AND BSD-3-Clause`）
- **包代码冻结提交 SHA**：`9f603e5ff216f2ce58d3c4c0eb4461a407913762`（对应 GitHub Tag/Release `v0.1.2` 与 Mooncakes `0.1.2` 归档源码）
- **变更要点**：新增 `Expression` `Add`/`Sub`/`Neg` 运算符与 `div`、原子变量回滚、基于 `errdefer` 的事务批添加 `add_constraints`、`has_variable`/`dump_summary`、JSON 场景动态 `remove_constraints`/`remove_edits`；补齐全部公开 API 单元测试（27/27）与 50 组含动态删约束/编辑变量的 `kiwisolver 1.4.9` 差分验证（860 次求值）；将 `moon.mod` 许可字段升级为复合 SPDX `Apache-2.0 AND BSD-3-Clause`。
- **工具链版本**：`moon 0.1.20261126` / `moonc v1.0.0-rc1+3c0520448` / `moonrun 0.1.20261126`
- **正式 GitHub 仓库**：https://github.com/matrix486/moonkiwi （默认分支：`main`）
- **GitHub Release (`v0.1.2`)**：https://github.com/matrix486/moonkiwi/releases/tag/v0.1.2
- **Mooncakes 包页面 (`0.1.2`)**：https://mooncakes.io/docs/matrix486/moonkiwi@0.1.2
- **包代码冻结 SHA 公开 CI**：https://github.com/matrix486/moonkiwi/actions/runs/49086078256 （`ubuntu-latest` / `macos-latest` / `windows-latest` 三平台全绿通过）
- **归档文件数**：`moon package --list` 共 **37** 个公开分发文件（含 `LICENSE`、`NOTICE`、`THIRD_PARTY_NOTICES.md`、`LICENSES/LICENSE-KIWI-BSD-3-Clause.txt`），零警告。
- **Mooncakes 公开 Registry 独立消费验证 (`0.1.2`)**：在独立目录 `_build/consumer-checks/registry-0-1-2` 执行 `moon add matrix486/moonkiwi@0.1.2`，核实下载包内上述 4 个许可/声明文件全部存在，验证新运算符、`add_constraints`、`contain`/`aspect_ratio` 与动态删约束 JSON 场景：
  - `moon check --deny-warn`：**PASS**
  - `moon test --target wasm-gc` / `wasm` / `js` / `native`：各 **3 / 3 PASS**

## 历史版本记录

### `v0.1.1` (`matrix486/moonkiwi@0.1.1`)
- **发布日期**：2026-12-13（初审许可合规整改版；保留历史记录）
- **包代码冻结提交 SHA**：`939f7131a8f42c22c3a9141a9ec9b828549b6cf4`
- **Mooncakes checksum**：`2bdff434cc8179dfad20ff8c647e379522d56ae67ae3ee3a7e787aa928b95dbb`（37 文件）
- **GitHub Release (`v0.1.1`)**：https://github.com/matrix486/moonkiwi/releases/tag/v0.1.1
- **公开 CI**：https://github.com/matrix486/moonkiwi/actions/runs/49083892368

### `v0.1.0` (`matrix486/moonkiwi@0.1.0`)
- **发布日期**：2026-11-30（初始发布版；保留历史记录）
- **包代码冻结提交 SHA**：`b7a7bf498af16763c4e64e959f8105c70469ebf2`
- **Mooncakes checksum**：`27b72509c0e03386cd8c54d511e29c318beba1fe193cb5b47c18534c12e79c50`（35 文件）
- **GitHub Release (`v0.1.0`)**：https://github.com/matrix486/moonkiwi/releases/tag/v0.1.0
- **公开 CI**：https://github.com/matrix486/moonkiwi/actions/runs/46448390732
