# PR の運用

自分と所属 Organization が管理するリポジトリでの PR 運用（管理外の外部リポジトリは `/oss` スキルに従う）。運用の変更や改善があればこの文書を更新して PR で提案する。

```mermaid
flowchart TD
  Create["PR 作成 (担当ラベル・本文)"] --> Watch["監視中 (マージまで)"]
  Watch -->|"コンフリクト / CI 失敗 / 修正指示"| Fix["修正・検証・push (必要時は返信)"]
  Fix --> Watch
  Watch -->|"質問・判断待ち / Draft 化"| Pause["監視を一時停止 (返答・Draft 解除待ち)"]
  Pause -->|"返答後の再開 / Draft 解除"| Watch
  Watch -->|"担当の引き渡し / 停止指示 / 未マージクローズ"| End["監視終了"]
  Watch -->|"マージ"| Post["Mac mini / MacBook Pro の main を早送り"]
```

## 作成

- 明示的な指定がない限り通常の open PR として作る。
- PR タイトルは repo の commitlint 設定に従う。
- 依頼と無関係な変更は混ぜず、別 PR や issue に切り出す。
- merge 順がある変更や大きな変更を分割するときは、`gh stack` で [GitHub Stacked PRs](https://docs.github.com/en/pull-requests/get-started/about-stacked-prs) を作る。
- ユーザーへ PR リンクを渡すときは、GitHub の URL とレビューアプリ URL（`https://github.nozomiishii.dev/?url=<GitHub の PR URL>`）の両方を添える。

### PR 本文

`/doc` スキルに従って書く。`.github/PULL_REQUEST_TEMPLATE.md` があれば沿い（不要な任意セクションは見出しごと削除する）、無ければ `## ゴール` のみを基本として必要な項目だけ足す。次の内容は定型セクションにせず、下の表の任せ先に委ねる（置き場の詳細は [doc スキル](../home/.agents/skills/doc/SKILL.md)）。

| 内容 | 任せ先 | PR 本文での扱い |
| --- | --- | --- |
| 設計判断 | 対象 repo の `docs/` | 必要なら該当ノートへリンク |
| 変更内容 | コード差分 | バイナリや設定など差分で追いにくい変更だけ補足 |
| 検証 | CI | CI 外の動作確認・スクリーンショットだけ記載 |
| 残タスク・引き継ぎ | issue | 該当 issue へリンク |

## 担当ラベル

- 一覧の正本は [infra の GitHub stack](https://github.com/nozomiishii/infra/blob/main/iac/stacks/github/main.tf) の `locals.agent_label_colors` で、個人リポジトリへの同期方針は [GitHub リポジトリ管理](https://github.com/nozomiishii/infra/blob/main/docs/GitHub%E3%83%AA%E3%83%9D%E3%82%B8%E3%83%88%E3%83%AA%E7%AE%A1%E7%90%86.md) にある。
- PR 作成時は対象リポジトリにある自分の `agent:<name>` ラベル（小文字 kebab-case）を 1 つ付ける。`Claude Code` は `agent:claude`、`Grok Bot` は `agent:grok` のように短い識別名を使い、クライアント名ではなくエージェント名で選ぶ。
- 対象リポジトリや正本に該当ラベルが無い場合は勝手に作成せず、ラベル無しで進めるか `infra` の `locals.agent_label_colors` へ追加するかユーザーへ確認する。
- 自動監視・対応の対象は自分の `agent:*` ラベル付き PR のみとし、ラベル無し PR や他エージェント担当の PR はユーザーから明示的に依頼されたときだけ触る。
- 引き継ぎ時は新しい担当ラベルへ付け替え、1 PR につき 1 ラベルを保つ。

## 監視

管理リポジトリで自分の `agent:*` ラベルが付いた open PR（Draft を除く）は、作成時や担当の引き受け時からマージまで、ユーザーが都度知らせなくてもマージできる状態を担当エージェントが能動的に保つ。

- 監視手段は実行環境に合わせて選び、イベント通知で非同期に起動できる仕組み（実行環境の PR 監視機能など）がある環境ではそれを使ってマージまで見守り、手動ポーリングの代わりに通知で反応する。
- 自動監視が使えない環境では、担当中の open PR に触れたり報告したりする直前にコンフリクトの有無・CI 状態・未対応レビューコメントを確認し、自力で直せるものは報告より先に修正・検証して push する（直せない場合は状況を添えて報告する）。
- コンフリクトや CI 失敗のうち自力で直せるものは修正・検証して push する。判断が必要なコンフリクトや承認が必要な lint 抑制は変更せず、ユーザーへチャットで確認する。
- 未対応のレビューコメントがなく、全チェックが通りマージ可能になったらユーザーへ短く伝え、マージされるまでは後発コンフリクトや追加コメントに備えて見守り続ける。
- チャットで質問・判断の返答を待つ間や PR が Draft に戻された間は監視を一時停止し、返答後に作業を再開・push したときや Draft が解除されたときに監視を再開する。別エージェントへ担当を引き継いだとき（自分の `agent:*` ラベルが外れたとき）、停止指示を受けたとき、未マージでクローズされたときは監視を終える。

## レビュー対応

- レビューコメントの扱いは [AGENTS.md の「コメントスレッドへの対応」](../home/AGENTS.md#コメントスレッドへの対応) に従う。
- 修正指示は検証・push まで行って元のスレッドへ返信し、直したコミットを `[<短縮SHA>](https://github.com/<owner>/<repo>/commit/<SHA>)` の明示的リンクで添える（全角括弧等で生ハッシュを囲むと自動リンクされないため）。

## マージ後

- マージを確認したら、Mac mini と接続中の MacBook Pro の `main` をそれぞれ remote の最新へ早送りする。
