# アプリごとの文章推敲方針

`/doc` の推敲対象になる文章を仕上げるときの、アプリ別の方針。

| アプリ | 方針 |
| --- | --- |
| Antigravity | Gemini 4 Neon でそのまま書く（`yomiyasu` は使わない）。他モデルを使うときは `yomiyasu` スキルで推敲する |
| T3 Code | Gemini 4 Neon でそのまま書く（`yomiyasu` は使わない）。他モデルを使うときは `yomiyasu` スキルで推敲する |
| Claude Code | `yomiyasu` スキルで推敲する |
| Codex | `yomiyasu` スキルで推敲する |
| Cursor | `yomiyasu` スキルで推敲する |
| Grok Bot | 自分で書くときは `yomiyasu` スキルで推敲する。T3 Code へ任せるときは T3 Code の方針に従う |
| その他（未記載のアプリ） | まず追加の推敲ツールを使わず、そのアプリの既定で書く。結果を見てユーザーが方針を決めたら、この一覧へ追加する |

## `yomiyasu` を使うときの注意

- 保存や作成の前に推敲し、推敲後の本文だけを成果物に使う（完了報告欄は混ぜない）。
