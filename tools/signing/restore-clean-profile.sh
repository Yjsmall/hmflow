#!/usr/bin/env bash
# 放弃 build-profile.json5 的本地签名注入，恢复入库的无签名版本。
# 用法：bash tools/signing/restore-clean-profile.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

git -C "$PROJECT_DIR" update-index --no-skip-worktree build-profile.json5
git -C "$PROJECT_DIR" checkout -- build-profile.json5
echo "已恢复入库版 build-profile.json5（signingConfigs 为空）。"
