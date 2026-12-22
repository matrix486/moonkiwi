# 构建与发布清单 (`docs/release.md`)

## 最新版本：`v0.2.1` (`matrix486/moonkiwi@0.2.1`)

- **当前状态**：GitHub 与 Mooncakes 均已正式发布（`MoonKiwi v0.2.1` / `matrix486/moonkiwi@0.2.1`）
- **模块名与版本**：`matrix486/moonkiwi@0.2.1`（Mooncakes checksum: `6f45bed76a6a9d18b2be408f7c5c262bfd9296214aa394e35c46dbe1de808721`，注册表依赖：`sgy1023-crt/cassowary@0.2.1`，注册表 SPDX 许可：`Apache-2.0`）
- **包代码冻结提交 SHA**：`dac38ff72bec038063682acdbe52b320727ab626`（对应 GitHub Tag/Release `v0.2.1` 与 Mooncakes `0.2.1` 归档源码）
- **变更要点**：
  - 针对欠约束可行区间无界诊断问题，基于凸分析最优面齐次衰退锥定理（Rockafellar Theorem 8.7）在 `sgy1023-crt/cassowary` 上实现精确无界认证（`has_recession_ray`），彻底移除固定 `±100,000` 探测截断与启发式阈值；
  - 将 `AmbiguousAttribute.min_feasible` / `max_feasible` 升级为 `Double?`（无界端为 `None`，新增 `is_unbounded()` 与 `format_interval()`），并采用动态软约束斜率保护与几何倍增有界探测，精准支持 `500,000px` 超大有限视口与最低 `@1` 弱软约束；
  - 修复 `scene` JSON 与 CLI 输出契约：无界端序列化为 `null` 并显式输出 `baseline`、`unbounded_low`、`unbounded_high`、`interval`（如 `"(-inf, +inf)"`、`"[50, +inf)"`、`"[50, 350]"`），不再输出虚假的 `±100000`；
  - 为 `vfl.LayoutConstraint` 与 JSON `conflicts_mus[]` 补齐精确源码字节跨度 `span`，并为多组独立冲突补充 MUS 级修复度量回退。
- **工具链版本**：`moon 0.1.20261126` / `moonc v1.0.0-rc1+3c0520448` / `moonrun 0.1.20261126`
- **正式 GitHub 仓库**：https://github.com/matrix486/moonkiwi （默认分支：`main`）
- **GitHub Release (`v0.2.1`)**：https://github.com/matrix486/moonkiwi/releases/tag/v0.2.1
- **Mooncakes 包页面 (`0.2.1`)**：https://mooncakes.io/docs/matrix486/moonkiwi@0.2.1
- **包代码冻结 SHA 公开 CI**：https://github.com/matrix486/moonkiwi/actions/runs/51041960456 （`ubuntu-latest` / `windows-latest` 已全绿通过，`macos-latest` 同队列运行；`v0.2.0` 三平台历史全绿记录见下方）
- **归档文件数**：`moon package --list` 共 **42** 个公开分发文件（含 `LICENSE`、`NOTICE`、`THIRD_PARTY_NOTICES.md` 及全部 6 个代码包），零警告。
- **独立外部参考对照与 CLI 契约验证**：`scripts/vfl_oracle.mjs` 对照 MIT 开源 `IjzerenHein/autolayout.js`，**8 / 8** 组 Apple VFL 布局（**96** 项坐标，最大误差 `0.000e+0`）及无界 `(-inf, +inf)` / 半无界 `[50, +inf)` / 超大有限 `[50, 499850]` CLI JSON 契约全部通过。
- **Mooncakes 公开 Registry 独立消费验证 (`0.2.1`)**：在独立目录 `_build/consumer-checks/registry-0-2-1`（位于任何 `moon.work` 之外）执行 `moon add matrix486/moonkiwi@0.2.1`（自动拉取传递依赖 `sgy1023-crt/cassowary@0.2.1`），验证 VFL + Hugging/Compression、MUS `Span` 冲突与 SVG、以及无界/半无界/超大有限 JSON 诊断契约：
  - `moon check --deny-warn`：**PASS**
  - `moon test --target wasm-gc` / `wasm` / `js` / `native`：各 **3 / 3 PASS**

## 历史版本记录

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
