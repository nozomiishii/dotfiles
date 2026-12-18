---
name: pr
description: >-
  自分や所属 Organization が管理するリポジトリで、PR の作成・更新、担当ラベル付与、PR 本文の編集、CI・コンフリクト・レビュー対応、マージ後の main 最新化や後処理を行うときに使う。fork 元・upstream を含む管理外リポジトリに関わる操作は対象外（oss スキルを使う）。
argument-hint: "[PR URL | PR 番号]（任意）"
---

# /pr

変更を適切な PR にまとめ（または既存の担当 PR を引き受け）、マージ可能な状態を保ち、マージ後の同期・片付け・振り返りまで行う。

```mermaid
flowchart LR
  Scope["1. 対象を確認"] -->|"管理外"| OSS["/oss へ任せる"]
  Scope -->|"管理リポジトリ"| Create["2. PR 作成・引き受け"]
  Create --> Keep["3. マージ可能状態を保つ"]
  Keep -->|"マージ後"| Post["4. main 最新化・片付け・報告"]
```

以下の基準をすべて満たすことを目指す。やり方や使うコマンドは実行環境に合わせて自由に選ぶ。PR のマージと GitHub review thread の Resolve は行わず、ユーザーへ任せる。

## 対象

自分と所属 Organization が管理するリポジトリの PR を対象とする。

- base と head のどちらかが管理外か所有者を判定できないときは、書き込みや変更を始める前に [oss スキル](../oss/SKILL.md) へ切り替える。
  - 管理外とは fork 元・upstream・他者のリポジトリを指す。書き込みや変更には stage・commit・push、PR やコメントの作成・編集・クローズ、レビュー投稿などを含む。
  - 管理外のリポジトリにはこのスキルの基準を使わず、[oss スキル](../oss/SKILL.md) に任せる。

## PR を作る

- 依頼や会話に関係する変更だけを含める（無関係な変更は混ぜず、必要なら別 PR や issue への切り出しを提案する）。
- マージ順がある変更や大きな変更を分けるときは、[GitHub Stacked PRs](https://docs.github.com/en/pull-requests/get-started/about-stacked-prs) で作る。
- 明示的な指定がなければ、Draft ではなく通常の open PR にする。
- PR タイトルは対象リポジトリの規約（commitlint 設定など）を満たす。

### PR 本文

[doc スキル](../doc/SKILL.md) に従い、`.github/PULL_REQUEST_TEMPLATE.md` があればそれに沿う（不要な任意セクションは見出しごと消す）。無ければ `## ゴール` を基本に必要な項目だけ書き、次の内容は定型セクションにしない。

| 内容 | 任せ先 | PR 本文での扱い |
| --- | --- | --- |
| 設計判断 | 対象 repo の `docs/` | 必要なら該当ノートへリンク |
| 変更内容 | コード差分 | バイナリや設定など差分で追いにくい変更だけ補足 |
| 検証 | CI | CI 外の動作確認・スクリーンショットだけ記載 |
| 残タスク・引き継ぎ | issue | 該当 issue へリンク |

### 担当ラベル

管理リポジトリの担当 PR には、自分の `agent:<name>` ラベル（小文字 kebab-case）を 1 つ付ける。

- クライアント名（T3 Code やエディタなど）ではなく、エージェントの短い名前を使う（例: `Claude Code` は `agent:claude`、`Grok Bot` は `agent:grok`）。
- 対象リポジトリに該当ラベルが無いときは勝手に作らず、ラベル無しで進めるか追加するかをユーザーへ確認する。
  - ラベル定義は [infra の GitHub stack](https://github.com/nozomiishii/infra/blob/main/iac/stacks/github/main.tf) の `locals.agent_label_colors`、個人リポジトリへの同期方針は [GitHub リポジトリ管理](https://github.com/nozomiishii/infra/blob/main/docs/GitHub%E3%83%AA%E3%83%9D%E3%82%B8%E3%83%88%E3%83%AA%E7%AE%A1%E7%90%86.md) にある。
- ラベル無し PR や他エージェント担当の PR は、ユーザーから頼まれたときだけ触る。
  - 担当を引き継ぐなら自分の `agent:*` ラベルへ付け替えて 1 PR につき 1 ラベルを保ち、単発の依頼ならラベルを変えず頼まれた作業だけ行う。

## マージまで

担当 PR はマージされるまで次をすべて満たす状態を保ち、満たしたらユーザーへ短く伝える。担当 PR とは、自分の `agent:*` ラベルが付いた open PR、またはラベル無しで担当する合意をした open PR（Draft を除く）を指す。

- base ブランチとのコンフリクトがない。
- 必須チェックを含む CI がすべて通っている。
- 未対応のレビューコメントがない。
  - 対応の判断と返し方は AGENTS.md の「コメントスレッドへの対応」に従う。
  - 修正指示への返信には、直したコミットを `[<短縮SHA>](https://github.com/<owner>/<repo>/commit/<SHA>)` のリンクで添える（全角括弧などでハッシュだけを囲むと自動リンクされないため）。

状態の確認は実行環境に合わせる。イベント通知がある環境では無駄なポーリングをせず通知で反応し、通知が無い環境でもユーザーが都度知らせずに済むようマージ可能になるまで確認を続ける。

## マージ後

マージを確認したら、[マージ後の詳細](references/post-merge.md) に従って次の順で締める。

1. 手元と他の管理マシン（Mac mini・接続中の MacBook Pro）にあるリポジトリ本体の `main` を最新へ早送りする。
2. この PR で使った手元の作業ブランチと PR 用 worktree のうち、安全に消せるものだけを片付ける。
3. 結果を報告し、要確認事項があれば確認、残作業があれば次の案内、完了なら振り返りを行って終える。
