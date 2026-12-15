---
tags:
  - dotfiles
  - ai-agent
aliases:
  - Superpowers
  - 開発フロー
  - brainstorming
  - writing-plans
---

# Superpowers による開発フロー

新機能や挙動が変わる修正の開発フロー（設計・計画・実装・レビュー）は自作スキルで抱えず、Claude Code の [Superpowers](https://github.com/obra/superpowers) プラグインに任せる。

## Superpowers に任せる理由

開発フローの細かな調整を自作スキルで保守し続ける負担を減らすため。

| 選択肢 | 特徴 |
| --- | --- |
| Superpowers に任せ、重複する自作スキルは置かない（採用） | 開発フローの保守コストを下げられる |
| 自作の `dev` スキルを維持する | 挙動を細かく決められるが、質問の出し方や plan mode の扱いなどを調整し続ける負担が残る |
| Superpowers と自作スキルを併用する | 同じ場面で 2 つのフローが動いて競合する |

- 仕様書と実装計画の置き場だけは [home/AGENTS.md](../home/AGENTS.md#設計) で `/doc` スキルを優先する指定を残し、実装完了前の敵対的レビューも同様に [home/AGENTS.md](../home/AGENTS.md#実装) で指定する

## 注意点

- プラン確定時の敵対的レビューや plan mode に入らない運用など細かな制御は、Superpowers 側の挙動か `home/AGENTS.md` のルールに委ねている
- Superpowers のアップデートでフローが変わったとき、`/doc` スキルの置き場ルールとずれていないか確認する
- 現状 Superpowers を有効にしているのは Claude Code のみ（[home/.claude/settings.json](../home/.claude/settings.json)）で、Codex 側の扱いは未定
