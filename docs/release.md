# 构建与发布清单 (`docs/release.md`)

## 最新版本：`v0.2.2` (`matrix486/moonkiwi@0.2.2`)

- **当前状态**：GitHub 与 Mooncakes 均已正式发布（`MoonKiwi v0.2.2` / `matrix486/moonkiwi@0.2.2`）
- **模块名与版本**：`matrix486/moonkiwi@0.2.2`（Mooncakes checksum: `8eaf3b3eb1a9fff2dcfd39b9d9fae7e4ea06517f47920e720f945d2d21c28736`，注册表依赖：`sgy1023-crt/cassowary@0.2.1`，注册表 SPDX 许可：`Apache-2.0`）
- **包代码冻结提交 SHA**：`c7e69fd6ca2af3f2ddc0c3e399bc8bcc91446b86`（对应 GitHub Tag/Release `v0.2.2` 与 Mooncakes `0.2.2` 归档源码）
- **变更要点**：
  - 彻底移除 `diagnose/ambiguity.mbt` 中在原软约束求解器上添加启发式弱编辑变量的端点探测逻辑；
  - 改用**标量变量级连通分量分解 + 分层权重带纯 `REQUIRED` 硬约束锁定精确最优面 `F* = { y in P | Z(y) <= Z* }`**：零违背带直接升格为 `REQUIRED`，正违背带以显式非负违背变量锁死 `sum (w_j / w_band_min) * e_j <= Z*_band / w_band_min`（`eps = 0.0` 优先），并在探测后按权重带逐层独立复验目标值，彻底消除极近优先级、极小正优先级、大倍率缩放及跨层软约束下唯一最优布局被误报为自由区间的问题；
  - 保留基于 Rockafellar 定理 8.7 的齐次衰退锥精确无界认证与可空 JSON 契约（`min_feasible`/`max_feasible`/`unbounded_low`/`unbounded_high`/`interval`），同时将 `vfl.priority_to_strength` 对 `(0, 250)` 的严格单调下界提升至 `1e-6` 以上避免被底层 `1e-8` 零阈值丢弃。
- **工具链版本**：`moon 0.1.20261126` / `moonc v1.0.0-rc1+3c0520448` / `moonrun 0.1.20261126`
- **正式 GitHub 仓库**：https://github.com/matrix486/moonkiwi （默认分支：`main`）
- **GitHub Release (`v0.2.2`)**：https://github.com/matrix486/moonkiwi/releases/tag/v0.2.2
- **Mooncakes 包页面 (`0.2.2`)**：https://mooncakes.io/docs/matrix486/moonkiwi@0.2.2
- **包代码冻结 SHA 公开 CI**：https://github.com/matrix486/moonkiwi/actions/runs/51211278340
- **归档文件数**：`moon package --list` 共 **42** 个公开分发文件（含 `LICENSE`、`NOTICE`、`THIRD_PARTY_NOTICES.md` 及全部 6 个代码包），零警告。
- **独立外部参考对照与 CLI 契约验证**：`scripts/vfl_oracle.mjs` 对照 MIT 开源 `IjzerenHein/autolayout.js`（**8 / 8** 组 Apple VFL 布局、**96** 项坐标，最大误差 `0.000e+0`），并端到端通过无界 `(-inf, +inf)` / 半无界 `[50, +inf)` / 超大有限 `[50, 499850]` / 4 组唯一最优软约束零误报回归 / 多层等权平局 `[60, 100]` & `[50, 90]` CLI JSON 契约断言。
- **Mooncakes 公开 Registry 独立消费验证 (`0.2.2`)**：在独立目录 `_build/consumer-checks/registry-0-2-2`（位于任何 `moon.work` 之外）执行 `moon add matrix486/moonkiwi@0.2.2`（自动拉取传递依赖 `sgy1023-crt/cassowary@0.2.1`），验证 VFL + Hugging/Compression、MUS `Span` 冲突与 SVG、无界/超大有限 JSON 诊断，以及极近优先级/大倍率唯一最优零误报与分层平局精确区间：
  - `moon check --deny-warn`：**PASS**
  - `moon test --target wasm-gc` / `wasm` / `js` / `native`：各 **4 / 4 PASS**

## 历史版本记录

### `v0.2.1` (`matrix486/moonkiwi@0.2.1`)
- **发布日期**：2026-12-22（衰退锥无界判定与 JSON 可空区间契约修复版；保留历史记录）
- **包代码冻结提交 SHA**：`dac38ff72bec038063682acdbe52b320727ab626`
- **Mooncakes checksum**：`6f45bed76a6a9d18b2be408f7c5c262bfd9296214aa394e35c46dbe1de808721`（42 文件）
- **GitHub Release (`v0.2.1`)**：https://github.com/matrix486/moonkiwi/releases/tag/v0.2.1
- **公开 CI（`v0.2.1` HEAD `eaa8b29` 全绿）**：https://github.com/matrix486/moonkiwi/actions/runs/51043633824

### `v0.2.0` (`matrix486/moonkiwi@0.2.0`)
- **发布日期**：2026-12-21（架构重构版：彻底移除自研 Cassowary 求解器、直接依赖 `sgy1023-crt/cassowary@0.2.1` 并构建 VFL/AutoLayout/MUS/歧义/SVG 工具链；保留历史记录）
- **包代码冻结提交 SHA**：`62cd8b5d87396965c50cd1f6279feb8f735dd1ad`
- **Mooncakes checksum**：`4b777cf9642e4e7c5d7d72faa3c0b98cd2315589cc2c3ecf7adee8b82e4407b9`（42 文件）
- **GitHub Release (`v0.2.0`)**：https://github.com/matrix486/moonkiwi/releases/tag/v0.2.0
- **公开 CI**：https://github.com/matrix486/moonkiwi/actions/runs/50817838791 （`ubuntu-latest` / `macos-latest` / `windows-latest` 全绿通过）

### `v0.1.2` (`matrix486/moonkiwi@0.1.2`)
- **发布日期**：2026-12-13（早期内置 Cassowary 求解器版本；已被 `v0.2.x` 替代，保留历史记录）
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
