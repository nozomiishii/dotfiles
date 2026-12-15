---
tags:
  - dotfiles
  - ai-agent
aliases:
  - PR タイトル
  - commitlint
  - gh シム
  - PreToolUse
---

# PR タイトルの検証方針

PR タイトルの commitlint 検証はローカルで行わず、GitHub Actions の必須チェックに任せる。

## ローカル検証を持たない理由

判定ロジックを CI の 1 箇所だけに絞り、環境依存のローカル実装を保守しないため。

| 選択肢 | 特徴 |
| --- | --- |
| CI にだけ任せる（採用） | 判定が 1 箇所に集まり、ローカルの環境依存コードを持たずに済む。違反したら `gh pr edit` で直せる |
| Claude Code / Codex の PreToolUse hook | 実行前のコマンド文字列を正規表現で解析するため、変数渡しのタイトルを検証できず `gh` 以外のコマンドにも誤爆する |
| `gh` の PATH ラッパー（シム） | 引数を正確に受け取れるが、PATH の順序やシェル起動方法に依存し、環境ごとの保守コストが高い |

- `gh` 本体にコマンド前後のフック機能は無く、組み込みコマンドと同名の [alias](https://cli.github.com/manual/gh_alias_set) や extension も作れないため、ローカルで止めるにはシェルの外側へ挟むしかない
- プライベートリポジトリの CI も自宅 Mac mini の self-hosted runner で無料実行できるため、ローカルで二重チェックする利点が薄い

## ローカル検証を入れる場合の落とし穴

`gh` の PATH ラッパーを検証した [クローズ済み PR](https://github.com/nozomiishii/dotfiles/pull/1640) で見つかった実測上の注意点。

- 本物の `gh` を探す判定に `realpath` などの外部コマンドを使うと、最小限の PATH しかない環境（非対話シェル等）で自分自身を呼び続けてハングする（bash の `-ef` なら外部コマンド不要）
- 引数からタイトルを取り出すとき、値を取るオプションの値を読み飛ばさないと、値に含まれる `-t` や `--title=` を誤認する
- Codex は `bash -lc` でコマンドを実行するため、macOS の `/etc/profile`（`path_helper`）が `~/.local/bin` を Homebrew より後ろへ回し、`.zprofile` の設定だけではラッパーが呼ばれない
- Cloud 環境にはローカルのラッパーが届かないため、配布と PATH 設定を別途組む必要がある
