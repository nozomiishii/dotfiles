#!/usr/bin/env bash
#
# check-pr-not-merged.sh - マージ済み・クローズ済み PR のブランチへの push を防ぐ
#
# すでにマージまたはクローズされた PR のブランチへ誤って push しないようにする。
# gh CLI 未導入・未認証・PR 未作成の場合はそのまま通過する。
#
# 使い方:
#   bash scripts/check-pr-not-merged.sh   # lefthook (pre-push)
#
set -euo pipefail

# gh CLI が未導入ならスキップ
if ! command -v gh &>/dev/null; then
  exit 0
fi

# gh が未認証ならスキップ
if ! gh auth status &>/dev/null; then
  exit 0
fi

# 現在のブランチ名を取得
branch=$(git branch --show-current)

# detached HEAD ならスキップ
if [ -z "$branch" ]; then
  exit 0
fi

# デフォルトブランチならスキップ
if [ "$branch" = "main" ] || [ "$branch" = "master" ]; then
  exit 0
fi

# このブランチに紐づく PR の状態を確認
state=$(gh pr view --json state --jq '.state' 2>/dev/null) || exit 0

if [ "$state" = "MERGED" ] || [ "$state" = "CLOSED" ]; then
  echo "ERROR: PR for branch '$branch' is already $state."
  echo ""
  echo "Create a new branch for additional changes:"
  echo "  git checkout -b <new-branch> origin/main"
  exit 1
fi
