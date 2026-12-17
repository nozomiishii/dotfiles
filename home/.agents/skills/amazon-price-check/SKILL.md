---
name: amazon-price-check
description: >-
  Amazon.co.jpの実価格をSerpApiとBright Dataで取り、他店と送料込みで比べて、1ヶ月以内のセールで待つべきかまで判定するときに使う。
---

# Amazon価格取得と買い時チェック

Amazon.co.jp のページは Muse の全環境（クラウドブラウザ、アプリ内ブラウザ、Mac側ブラウザ）からブロックされる。価格はページを開かず、コネクター経由で取る。あわせて他店との比較と、買い時の判定までを1つの流れにする。

## 商品の特定

- リピート購入は、まず brain の items（`brain/dashboards/items.md` と `brain/items/` のノート）で商品・型番・購入先リンクを特定してから進む。

- Amazon の価格取得には ASIN が要る。brain のノートや過去の購入記録にある商品URLから ASIN を取り、推測で作らない。

- ASIN が分からない商品は、他店や検索で商品を特定してから ASIN を確定する。キーワード検索で Amazon 価格を取る経路は無い。

## Amazon価格の取得順

- まず SerpApi（コネクター `custom.serpapi`）で取る。通常在庫の商品はこれで価格が返る。手順は `~/workspace/custom-connectors/custom.serpapi/CONNECTOR.md` に従う。

- SerpApi で価格が空（null）なら、在庫切れと決めつけず Bright Data（コネクター `custom.brightdata`）で取り直す。マーケットプレイスのみの商品は SerpApi では価格が空になり、Bright Data では他の出品者の最安が取れる（2026-12-13 実測: フロアフロス45m ¥910、コンクールF ¥1,330、どちらも送料無料）。手順は `~/workspace/custom-connectors/custom.brightdata/CONNECTOR.md` に従う。

- Bright Data で HTTP 400 `Customer is not active` が返ったら、アカウント有効化や本人確認やゾーン作成の問題ではない（一時的な状態で、同じ呼び出しが後で成功した実績がある）。少し置いて同じ呼び出しを再試行し、本人に設定確認を頼まない。

- SerpApi は ASIN 1件で1検索を消費し、無料枠は月250回。複数商品はまとめて1回で取り、同じ商品を同日に取り直さない。

- 取得した価格には取得日を添える。過去の価格を現在の価格として使わない。

## 他店との比較

- 候補店は Amazon、ヨドバシ、楽天、Bic Camera、マツモトキヨシ。比較は送料込みの合計で見る。

- ポイント還元は条件（エントリー、買いまわり店舗数、支払い方法）と一緒に書き、単品購入時の実質と条件を満たした場合の実質を混同しない。

- 価格・還元率・キャンペーン条件は一次情報で確認できたものだけを使う。確認できなければ「確認できていない」と明記し、購入提案を保留する。

- 商品を紹介するときは、ラベルつきマークダウンリンクを必ず添える。URLを裸で貼らない。

## 買い時の判定

- 購入しそうなときは、価格だけでなく年間を通して今買うタイミングでいいのかも調べる。

- 1ヶ月以内に待てるセールがあるなら、待つ方を提案し、セール期間中の実価格確認を入れる提案をする。セールの日程や割引率は公式情報で確認し、例年パターンからの予想は予想と明記する。

- 値下げアラートの常時監視はしない。買いたい時点でその場で調べ、最安で買うのが基本の形。

## Available connectors

- SerpApi（`custom.serpapi`）: 既知ASINの Amazon 価格取得。`~/workspace/custom-connectors/custom.serpapi/CONNECTOR.md`
- Bright Data（`custom.brightdata`）: マーケットプレイスのみの商品の最安取得。`~/workspace/custom-connectors/custom.brightdata/CONNECTOR.md`
