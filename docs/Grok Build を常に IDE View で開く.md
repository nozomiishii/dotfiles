---
tags:
  - dotfiles
  - macos
aliases:
  - Grok Build IDE
  - Grok Build
  - Cursor
  - IDE View
  - Agent View
  - --classic
  - vscode-project-manager
  - Raycast
---

# Grok Build を常に IDE View で開く

[grok_build_ide_app.sh](../scripts/darwin/grok_build_ide_app.sh) で `~/Applications/Grok Build IDE.app` を生成し、Raycast の [Visual Studio Code - Project Manager](https://www.raycast.com/MarkusLanger/vscode-project-manager) から常に `--classic`（IDE View）で開けるようにする。

```text
Raycast（Visual Studio Code - Project Manager）
  → ~/Applications/Grok Build IDE.app にフォルダを渡す
  → バンドル内の Contents/Resources/app/bin/code が grok-build --classic を実行
  → Grok Build が Agents Window ではなく IDE View で開く
```

## ラッパー `.app` にしている理由

Grok Build（旧 Cursor）は `--classic` 無しで開かれると、起動設定（`Window Restoration`）や直前のウィンドウ状態によって Agents Window（Agent View）側で開く。Raycast の [Visual Studio Code - Project Manager](https://www.raycast.com/MarkusLanger/vscode-project-manager) は指定アプリを macOS 標準の「アプリで開く」で呼ぶため、CLI オプションを直接渡せない。

| 選択肢 | 特徴 |
| --- | --- |
| ラッパー `.app` を生成する（採用） | 既存の Raycast 拡張（検索・タグ絞り込み・`projects.json` 連携・Store 更新）をそのまま維持しつつ、必ず `--classic` で開ける |
| Grok Build の `Window Restoration` を `Last Used Windows` にする | 設定変更だけで済むが、直前に Agents Window を使っていた場合などは Agent View 側へ寄ることがある |
| Raycast 拡張をフォークしてローカル版にする | ラッパー `.app` は不要だが、Raycast Store からの自動更新が止まり保守の手間が増える |

## 仕組み

- リモートプロジェクト（`vscode-remote://`）を開くとき、[Visual Studio Code - Project Manager](https://www.raycast.com/MarkusLanger/vscode-project-manager) は `<app>/Contents/Resources/app/bin/code` を直接実行するため、本体ランチャーも同じパスに置いて AppleScript と共有している
- `LSUIElement` を有効にして Dock アイコンの点滅を防ぎ、`LSHandlerRank` を `Alternate` にして他アプリのファイル関連付けを奪わないようにしている

## 注意点

- Raycast 拡張側の `VSCode` 設定項目で `Grok Build IDE` を選ぶ必要がある（初回のみ手動）
- 将来 [Visual Studio Code - Project Manager](https://www.raycast.com/MarkusLanger/vscode-project-manager) に CLI 引数設定が追加されるか、Grok Build 側で外部オープンを常に IDE View へ固定する設定が追加されたら、このラッパー `.app` は削除してよい
