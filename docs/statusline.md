---
tags:
  - dotfiles
  - ai-agent
aliases:
  - statusline
  - statusline.sh
  - Claude Code statusline
---

# Statusline 実装ガイド

Claude Code の statusline（[home/.claude/settings.json](../home/.claude/settings.json) の `statusLine` と [home/.claude/statusline.sh](../home/.claude/statusline.sh)）を編集・確認するときの手順。

## worktree の変更をローカルで確認する

`~/.claude/statusline.sh` は通常、本体リポジトリの `home/` を指している（詳細は [dotfiles のリンク管理](dotfilesのリンク管理.md#注意点)）。

- worktree で編集した `statusline.sh` を PR 前に試したいときは、`mise -C <worktree> bootstrap dotfiles apply --force` で一時的にリンクを向ける
- 確認が終わったら本体リポジトリで `mise bootstrap dotfiles apply --yes --force` を実行して本体の `home/` へ戻す

## 色やレイアウトの候補を見比べる

`\033[32m` のような ANSI エスケープは文字列のままでは見た目が分からないため、実際の Claude Code 上に表示して見比べる。

- `statusline.sh` を一時的に複数行出力にし、各行に異なる色コードとラベルを並べる
- Claude Code を再描画して全候補を見比べる

## PR 本文に before / after を載せる

PR 本文には修正前後の表示例を載せる。

````markdown
## Statusline before / after

Before:

```text
example worktree:(sample-wt) git:(main) !1
Opus 4.7 | high | 12% | [editor]
```

After:

```text
example worktree:(sample-wt) git:(main) !1
Opus 4.7 | high | 12% | h 18% (2h30m) | [editor]
```
````
