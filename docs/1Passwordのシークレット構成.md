---
tags:
  - dotfiles
aliases:
  - 1Password
  - シークレット管理
  - op://
  - OP_SERVICE_ACCOUNT_TOKEN
  - vault
  - section
---

# 1Password のシークレット構成

1Password の item は発行元サービス単位で作り、環境は vault ではなく section で分け、ブラウザに配る値は入れない（命名ルールは [home/AGENTS.md](../home/AGENTS.md#シークレット管理) を参照）。

## ブラウザに配る値を 1Password に入れない理由

ブラウザ向けの値はフロントエンドの成果物に含まれて公開されるため、1Password に入れても秘密にならない。

- たとえば Sentry の DSN も公開して問題ないと [Sentry 公式ドキュメント](https://docs.sentry.io/concepts/key-terms/dsn-explainer/) に明記されている

## item を発行元サービス単位にする理由

同じ値を複数箇所へコピーせず、ローテーション時の修正を 1 つの item で完結させるため。

| 選択肢 | 特徴 |
| --- | --- |
| 発行元のサービスごとに 1 item、値は section で分ける（採用） | 複数の `.env.tpl` から同じ item を参照でき、1Password 上で field 名から環境変数名も分かる |
| `.env.tpl` ごとに 1 item | 同じ値を複数の item へコピーすることになり、ローテーションで直し漏れが起きやすい |
| 鍵 1 つごとに 1 item（組み込みの `credential` 等） | `infra` の vault とはそろうが、item を複製して古い値を使い回す事故が起きやすく、環境変数名も見えない |

## section 名の決め方

section 名は発行元の画面で付けた鍵名ではなく、使う範囲（`<app>-<env>` または `<env>`）にする。

| 選択肢 | 特徴 |
| --- | --- |
| 使う範囲 `<app>-<env>`（採用） | どのアプリ・環境向けかが 1Password 上で一目で分かる。アプリをまたぐ鍵（Cloudflare の API token など）は値を分けないため section 自体が要らない |
| 発行元の画面で付けた鍵名 | アプリをまたぐ鍵にも名前を付けやすいが、参照側から使う範囲が読み取りにくい |

## 後から section を分けるときの挙動

値を分ける必要が出たタイミングで後から section を切っても、古い参照が黙って別の値を読むことはない。

- 1 つの item 内に同じ名前の field が 2 つ以上あると、section を省いた参照は `op` がエラーで止める（[1Password コミュニティの公式回答](https://www.1password.community/developers-69/how-to-specify-password-that-is-not-in-section-11038)）

## 全環境で同じ値の扱い

`<app>-shared` のような共通 section は作らず、全環境で同じ値が必要な変数（例: Better Auth の `OAUTH_PROXY_SECRET`）も環境ごとの section にそれぞれ書く。

- 1Password には section の継承が無いため、共通 section を作ると後から本番用の値を切り出したときに `.env.tpl` の参照先を直し忘れてもエラーにならない
- 全環境で同じ値が必要な環境変数が増えたら、共通 section を作らない方針を見直す

## 環境ごとに vault を分けない理由

環境は vault ではなく 1 つの vault 内の section で分け、GitHub に置くシークレットを `OP_SERVICE_ACCOUNT_TOKEN` 1 本に保つ。

- [1Password 公式の例](https://www.1password.dev/cli/secrets-environment-variables) にある環境別 vault（`op://$APP_ENV/...`）を使う場合、Service Account が読める vault は[作成後に変更できない](https://www.1password.dev/service-accounts/manage-service-accounts)ため、GitHub に 2 本目のトークンが要る
- 本番用の値だけを別 vault へ分けても、preview を作る Cloudflare の API token などはアカウント単位の権限を持つため、PR の CI が触れられる範囲は実質変わらない
- Service Account は許可された vault 内の item をすべて読めるため、共有 vault は読むリポジトリの組み合わせごとに分ける

## 注意点

- `infra` リポジトリの vault とは item の作り方がそろわない
- 全環境で同じ値を使う変数は section の数だけ書くため、ローテーション時の修正も section 単位で必要になる
- PR の CI が使う Service Account から本番の値も読める
