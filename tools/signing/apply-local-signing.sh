#!/usr/bin/env bash
# 将本机调试签名注入 build-profile.json5，并让 git 忽略该文件的本地改动
# （skip-worktree），保证签名口令永远不进版本库。
#
# 用法：bash tools/signing/apply-local-signing.sh
# 前置：tools/signing/build-profile.signed.local.json5 存在（含本机签名块）。
#       若在新机器上没有该文件：用 DevEco Studio 打开工程 →
#       File > Project Structure > Signing Configs → 勾选 Automatically
#       generate signature，DevEco 会生成新的调试证书并写回
#       build-profile.json5；随后把该文件复制为
#       tools/signing/build-profile.signed.local.json5 备份。
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
LOCAL_COPY="$SCRIPT_DIR/build-profile.signed.local.json5"
TARGET="$PROJECT_DIR/build-profile.json5"

if [ ! -f "$LOCAL_COPY" ]; then
  echo "错误：缺少 $LOCAL_COPY" >&2
  echo "请先用 DevEco Studio 生成调试签名（见文件头注释），再备份为该文件。" >&2
  exit 1
fi

cp "$LOCAL_COPY" "$TARGET"
git -C "$PROJECT_DIR" update-index --skip-worktree build-profile.json5
echo "已注入本机签名：build-profile.json5"
echo "已设置 skip-worktree：本地口令改动不会被 git 跟踪或提交。"
