# アプリごとの推敲方針

| アプリ | 何で推敲するか |
| --- | --- |
| Antigravity | なし（Gemini 4 Neon のみ。他モデルは `yomiyasu`） |
| T3 Code | なし（Gemini 4 Neon のみ。他モデルは `yomiyasu`） |
| Claude Code | `yomiyasu` |
| Codex | `yomiyasu` |
| Cursor | `yomiyasu` |
| Grok Bot | `yomiyasu` |
| 未記載のアプリ | なし |

## 補足

- Grok Bot から T3 Code へ任せるときは、T3 Code の方針に従う。
- 未記載のアプリは、まず追加の推敲をせず既定で試し、結果を見てユーザーが方針を決めたら表に追加する。
- `yomiyasu` スキルは保存・作成の前に使い、推敲後の本文だけを成果物に使う（完了報告欄は混ぜない）。
