# 构建与发布清单 (`docs/release.md`)

- **当前状态**：GitHub 与 Mooncakes 均已正式发布（`MoonKiwi v0.1.0` / `matrix486/moonkiwi@0.1.0`）
- **模块名与版本**：`matrix486/moonkiwi@0.1.0`（Mooncakes checksum: `27b72509c0e03386cd8c54d511e29c318beba1fe193cb5b47c18534c12e79c50`）
- **包代码冻结提交 SHA**：`b7a7bf498af16763c4e64e959f8105c70469ebf2`（对应 GitHub Tag/Release `v0.1.0` 与 Mooncakes `0.1.0` 归档源码）
- **工具链版本**：`moon 0.1.20261126` / `moonc v1.0.0-rc1+3c0520448` / `moonrun 0.1.20261126`
- **正式 GitHub 仓库**：https://github.com/matrix486/moonkiwi （默认分支：`main`）
- **GitHub Release (`v0.1.0`)**：https://github.com/matrix486/moonkiwi/releases/tag/v0.1.0
- **Mooncakes 包页面 (`0.1.0`)**：https://mooncakes.io/docs/matrix486/moonkiwi@0.1.0
- **包代码冻结 SHA 公开 CI**：https://github.com/matrix486/moonkiwi/actions/runs/46448390732 （`ubuntu-latest` / `macos-latest` / `windows-latest` 三平台全绿通过）

## 分发边界与包归档验证

1. **归档构建与清单**：`moon package --list` 打包生成 `_build/publish/matrix486-moonkiwi-0.1.0.zip`，包含 **35** 个公开分发文件，零警告。
2. **分发卫生核查**：
   - `.gitignore` 与 `.moonignore` 同步排除 `/_build/`、`/.mooncakes/`、`/.repos/`、`/release-local/`、`/output/`、`/.git/`、`/.github/`、`/scripts/` 及 `/submission-proposal.md`；
   - 已对全部 Git 跟踪文件与全量提交历史执行敏感信息与路径扫描，未检出本机路径、凭据或跨项目信息。
3. **Mooncakes 公开 Registry 独立消费验证**：在独立目录 `_build/consumer-checks/registry-0-1-0`（未处于任何本地 `moon.work` 重定向中）执行 `moon add matrix486/moonkiwi@0.1.0`，从公网下载包并验证 `core`/`solver`/`layout`/`scene` 公开 API：
   - `moon check --deny-warn`：**PASS**
   - `moon test --target wasm-gc`：**3 / 3 PASS**
   - `moon test --target wasm`：**3 / 3 PASS**
   - `moon test --target js`：**3 / 3 PASS**
   - `moon test --target native`：**3 / 3 PASS**
