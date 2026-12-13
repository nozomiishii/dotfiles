# PR の運用

自分と所属 Organization が管理するリポジトリでの PR 運用（管理外の外部リポジトリは `/oss` スキルに従う）。運用の変更や改善があればこの文書を更新して PR で提案する。

```mermaid
flowchart TD
  Create["PR 作成 (担当ラベル・本文)"] --> Watch["監視中 (until: merged)"]
  Watch -->|"コンフリクト / CI 失敗 / 修正指示"| Fix["修正・検証・push (必要時は返信)"]
  Fix --> Watch
  Watch -->|"質問・判断待ち / Draft 化"| Pause["unwatch して確認"]
  Pause -->|"再開・Draft 解除・push"| Watch
  Watch -->|"引き継ぎ・停止指示・未マージクローズ"| End["監視終了"]
  Watch -->|"マージ通知"| Post["Mac mini / MacBook Pro の main を早送り"]
```

## 作成

- 明示的な指定がない限り通常の open PR として作る。
- PR タイトルは repo の commitlint 設定に従う。
- PR に依頼と無関係な変更を混ぜない。
- merge 順がある変更や大きく分割する変更は、`gh stack` で [GitHub Stacked PRs](https://docs.github.com/en/pull-requests/get-started/about-stacked-prs) を作る。
- ユーザーへ PR リンクを渡すときは、GitHub の URL とレビューアプリ URL（`https://github.nozomiishii.dev/?url=<GitHub の PR URL>`）の両方を添える。

### 担当ラベル

- 一覧の正本は [infra の GitHub stack](https://github.com/nozomiishii/infra/blob/main/iac/stacks/github/main.tf) の `locals.agent_label_colors` で、個人リポジトリへの同期方針は [GitHub リポジトリ管理](https://github.com/nozomiishii/infra/blob/main/docs/GitHub%E3%83%AA%E3%83%9D%E3%82%B8%E3%83%88%E3%83%AA%E7%AE%A1%E7%90%86.md) にある。
- PR 作成時は対象リポジトリにある自分の `agent:<name>` ラベル（小文字 kebab-case）を 1 つ付ける。`Claude Code` は `agent:claude`、`Grok Bot` は `agent:grok` のように短い識別名を使い、クライアント名ではなくエージェント名で選ぶ。
- 対象リポジトリや正本に該当ラベルが無い場合は勝手に作成せず、ラベル無しで進めるか `infra` の `locals.agent_label_colors` へ追加するかユーザーへ確認する。
- 自動監視・対応の対象は自分の `agent:*` ラベル付き PR のみとし、ラベル無し PR はユーザーから明示的に依頼されたときだけ触る。
- 引き継ぎ時は新しい担当ラベルへ付け替え、1 PR につき 1 ラベルを保つ。

### PR 本文

`/doc` スキルに従って書く。`.github/PULL_REQUEST_TEMPLATE.md` があれば沿い（不要な任意セクションは見出しごと削除する）、無ければ `## ゴール` のみを基本として必要な項目だけ足す。次の 4 つは定型セクションにせず任せる（置き場の詳細は [doc スキル](../home/.agents/skills/doc/SKILL.md)）。

| 内容 | 任せ先 | PR 本文での扱い |
| --- | --- | --- |
| 設計判断 | 対象 repo の `docs/` | 必要なら該当ノートへリンク |
| 変更内容 | コード差分 | バイナリや設定など差分で追いにくい変更だけ補足 |
| 検証 | CI | CI 外の動作確認・スクリーンショットだけ記載 |
| 残タスク・引き継ぎ | issue | 該当 issue へリンク |

## 監視と対応

管理リポジトリで自分の `agent:*` ラベルが付いた open PR（Draft を除く）は、担当エージェントがマージ可能状態を保つ。

### 監視の開始と停止

- `watch_pull_request` が使える環境（T3 Code 等）では、未監視 PR の作成・push 時または再開時に、親スレッドから `until: "merged"` で有効にしてターンを終える。サブエージェントは呼ばず、監視中の追加 push でも再呼び出ししない。
- チャットで質問・判断の返答を待つとき、担当ラベルを引き継いだとき、PR が Draft に戻されたとき、停止指示を受けたときは `unwatch_pull_request` で止める（返答後の再開・Draft 解除・push 時に再び有効にする）。
- `watch_pull_request` が使えない環境では、担当中の open PR を報告する直前に `mergeable`・CI 状態・未対応レビューコメントを確認し、自力で直せるものは報告より先に修正・検証して push する（直せない場合は状況を添えて報告する）。

### 通知ごとの動き

- コンフリクトや CI 失敗の通知で自力で直せるものは修正・検証して push し、手動ポーリングせず次の通知を待つ。判断が必要な競合や承認が必要な lint 抑制は変更せず確認する。
- 新規レビューコメントは [AGENTS.md](../home/AGENTS.md) の「コミュニケーション」に従う。修正指示は検証・push まで行って元のスレッドへ返信し、直したコミットを `[<短縮SHA>](https://github.com/<owner>/<repo>/commit/<SHA>)` の明示的リンクで添える（全角括弧等で生ハッシュを囲むと自動リンクされないため）。
- 全チェック通過の通知を受けたらマージ可能になった旨を短く伝え、後発コンフリクトに備えて監視を続ける。
- マージ通知を受けたら下の「マージ後」を実行し、未マージのクローズ通知では追加操作をせず終える。

## マージ後

- Mac mini と接続中の MacBook Pro の `main` を、それぞれ remote の最新へ早送りする。
