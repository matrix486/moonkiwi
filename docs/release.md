# 构建与发布清单 (`docs/release.md`)

## 最新版本：`v0.2.0` (`matrix486/moonkiwi@0.2.0`)

- **当前状态**：GitHub 与 Mooncakes 均已正式发布（`MoonKiwi v0.2.0` / `matrix486/moonkiwi@0.2.0`）
- **模块名与版本**：`matrix486/moonkiwi@0.2.0`（Mooncakes checksum: `4b777cf9642e4e7c5d7d72faa3c0b98cd2315589cc2c3ecf7adee8b82e4407b9`，注册表依赖：`sgy1023-crt/cassowary@0.2.1`，注册表 SPDX 许可：`Apache-2.0`）
- **包代码冻结提交 SHA**：`62cd8b5d87396965c50cd1f6279feb8f735dd1ad`（对应 GitHub Tag/Release `v0.2.0` 与 Mooncakes `0.2.0` 归档源码）
- **架构与变更要点**：
  - 针对初审关于底层 Cassowary 求解器与 `sgy1023-crt/cassowary` 重合的反馈，彻底移除自研 `core/`、`solver/`、`layout/` 与上游 Kiwi 改写源码；
  - 在 `moon.mod` 中直接声明运行时依赖 `sgy1023-crt/cassowary@0.2.1`；
  - 原创构建 MoonBit 生态零重合的上层布局工具链：`vfl/`（Apple AutoLayout Visual Format Language 词法/语法解析与溯源 IR 编译器）、`autolayout/`（固有尺寸、`Hugging`/`Compression Resistance` 竞争与多视口响应式断点引擎）、`diagnose/`（Deletion-based MUS 冲突最小核隔离、最小松弛修复建议与双向弱扰动欠约束歧义区间探测器）、`svg/`（自包含线框与冲突诊断卡可视化导出）、`scene/`（声明式 JSON 引擎）与 `cmd/moonkiwi/` CLI；
  - 项目仓库现为纯原创 `Apache-2.0` 代码，依赖许可边界记录于 `NOTICE` 与 `THIRD_PARTY_NOTICES.md`。
- **工具链版本**：`moon 0.1.20261126` / `moonc v1.0.0-rc1+3c0520448` / `moonrun 0.1.20261126`
- **正式 GitHub 仓库**：https://github.com/matrix486/moonkiwi （默认分支：`main`）
- **GitHub Release (`v0.2.0`)**：https://github.com/matrix486/moonkiwi/releases/tag/v0.2.0
- **Mooncakes 包页面 (`0.2.0`)**：https://mooncakes.io/docs/matrix486/moonkiwi@0.2.0
- **包代码冻结 SHA 公开 CI**：https://github.com/matrix486/moonkiwi/actions/runs/50817838791 （`ubuntu-latest` / `macos-latest` / `windows-latest` 三平台 × 四后端全绿通过）
- **归档文件数**：`moon package --list` 共 **42** 个公开分发文件（含 `LICENSE`、`NOTICE`、`THIRD_PARTY_NOTICES.md` 及全部 6 个代码包），零警告。
- **独立外部参考对照验证**：`scripts/vfl_oracle.mjs` 对照 MIT 开源 `IjzerenHein/autolayout.js`，**8 / 8** 组 Apple VFL 布局（**96** 项坐标）全部匹配，最大误差 `0.000e+0`。
- **Mooncakes 公开 Registry 独立消费验证 (`0.2.0`)**：在独立目录 `_build/consumer-checks/registry-0-2-0`（位于任何 `moon.work` 之外）执行 `moon add matrix486/moonkiwi@0.2.0`（自动拉取传递依赖 `sgy1023-crt/cassowary@0.2.1`），验证 VFL + Hugging/Compression、MUS 冲突核 + 歧义区间 + SVG 诊断卡以及 JSON 布局导出 SVG：
  - `moon check --deny-warn`：**PASS**
  - `moon test --target wasm-gc` / `wasm` / `js` / `native`：各 **3 / 3 PASS**

## 历史版本记录

### `v0.1.2` (`matrix486/moonkiwi@0.1.2`)
- **发布日期**：2026-12-13（早期内置 Cassowary 求解器版本；已被 `v0.2.0` 替代，保留历史记录）
- **包代码冻结提交 SHA**：`9f603e5ff216f2ce58d3c4c0eb4461a407913762`
- **Mooncakes checksum**：`014c88d8be8680669b8e860144912dbd7a5a097bd367af5c6e3df789a62f38c4`（37 文件）
- **GitHub Release (`v0.1.2`)**：https://github.com/matrix486/moonkiwi/releases/tag/v0.1.2
- **公开 CI**：https://github.com/matrix486/moonkiwi/actions/runs/49086078256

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
