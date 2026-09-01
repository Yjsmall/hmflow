# 签名配置管理

`build-profile.json5` 的 `signingConfigs` 含调试证书口令，属于本机配置，
**不入库**。入库版本中 `signingConfigs` 恒为 `[]`。

## 本机日常使用

```bash
bash tools/signing/apply-local-signing.sh   # 注入本机签名（幂等）
hvigorw assembleHap                          # 之后可产出 entry-default-signed.hap
```

apply 脚本会对 `build-profile.json5` 设置 `git update-index --skip-worktree`，
因此 DevEco Studio 重写该文件（口令轮换等）不会出现在 `git status` 里，
也不可能被误提交。

## 恢复干净版

```bash
bash tools/signing/restore-clean-profile.sh
```

## 新机器 / 口令丢失

调试证书可随时重新生成，不依赖备份：

1. DevEco Studio 打开工程 → File > Project Structure > Signing Configs →
   勾选 *Automatically generate signature*；
2. DevEco 生成新证书（`~/.ohos/config/`）并把 signingConfigs 写回
   `build-profile.json5`；
3. 复制 `cp build-profile.json5 tools/signing/build-profile.signed.local.json5`
   作为本机备份，并确认该文件被 .gitignore 忽略。

## 文件清单

- `build-profile.signed.local.json5` — 本机签名完整配置（git-ignored，含口令）
- `apply-local-signing.sh` — 注入 + skip-worktree
- `restore-clean-profile.sh` — 恢复入库版
