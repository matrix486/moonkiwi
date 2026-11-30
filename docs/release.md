# 本地构建与待发布清单 (`docs/release.md`)

- **当前状态**：已完成目标账号与模块配置更新，准备推送至 GitHub 并发布至 Mooncakes
- **模块名与版本**：`matrix486/moonkiwi@0.1.0`
- **工具链版本**：`moon 0.1.20261126` / `moonc v1.0.0-rc1+3c0520448` / `moonrun 0.1.20261126`
- **正式 GitHub 仓库**：https://github.com/matrix486/moonkiwi （默认分支：`main`）
- **Mooncakes 包页面**：`待发布` (`https://mooncakes.io/docs/matrix486/moonkiwi@0.1.0`)
- **远端 CI 运行链接**：`待推送后补齐`

## 本地归档与分发卫生核查

1. **打包产物**：`_build/publish/moonkiwi-moonkiwi-0.1.0.zip`（`moon package --list` 共 **32** 个文件）。
2. **忽略清单**：`.gitignore` 与 `.moonignore` 已排除 `/_build/`、`/.mooncakes/`、`/.repos/`、`/release-local/`、`/output/`、`/.git/`、`/.github/`、`/scripts/` 及 `/submission-proposal.md`。
3. **本地消费测试**：解压至 `release-local/archive-extracted` 后，在 `release-local/consumer-smoke` 中通过 `moon check --deny-warn` 与 `wasm-gc` / `js` 测试（`23 / 23 PASS`）。

## 后续发布步骤（待账号授权后执行）

1. 确认目标 GitHub owner/repo、Git 提交身份与 Mooncakes namespace，同步更新 `moon.mod`（含 `name`、`repository`）、各 `moon.pkg` 导入路径及 `README.mbt.md` / `README.md`。
2. 重新执行 `moon fmt --check`、`moon check --deny-warn`、`moon test` 与 `moon info`。
3. 推送 `main` 分支到目标公开 GitHub 仓库，确认 `.github/workflows/ci.yml` 在最终 SHA 上全部通过。
4. 执行 `moon publish` 发布确切版本至 `mooncakes.io`，随后在全新隔离目录执行 `moon add <namespace>/moonkiwi@0.1.0` 完成独立公网消费验证。
5. 将确切仓库链接、CI 链接与包页面回填到 `docs/acceptance-review.md` 与 `submission-proposal.md`。
