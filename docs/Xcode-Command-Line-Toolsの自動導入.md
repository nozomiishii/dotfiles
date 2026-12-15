---
tags:
  - dotfiles
  - macos
aliases:
  - Xcode CLT
  - Command Line Tools
  - softwareupdate
  - xcode-select
  - install.sh
---

# Xcode Command Line Tools の自動導入

[install.sh](../install.sh) では、Xcode Command Line Tools（CLT）が未導入の Mac でも 1 回の実行で完了するよう、`softwareupdate` によるヘッドレス導入を使う。

## GUI インストーラーではなくヘッドレス導入を使う理由

初回セットアップを `curl | bash` の 1 回で終わらせるため、`softwareupdate` で CLI から直接入れる。

| 選択肢 | 特徴 |
| --- | --- |
| `sudo softwareupdate -i` でヘッドレス導入（採用） | 1 回の実行で最後まで完了する。失敗したときだけ GUI へフォールバックする |
| `xcode-select --install` で GUI を開いて終了 | Apple 公式の手順だが、ダウンロード完了を待って `install.sh` をもう一度実行する手間がかかる |

- [Homebrew の install.sh](https://github.com/Homebrew/install/blob/master/install.sh) と同じ仕組みで、一時ファイル `/tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress` を置いて `softwareupdate -l` からラベルを取得する
- 先頭で `request_admin_privileges` を呼び、パスワード入力を最初の 1 回にまとめる
  - インストール中限定の `NOPASSWD` sudoers が効き続けるため、CLT の長いダウンロード中も途中で認証が切れない
  - ヘッドレス導入が失敗して終了する稀なケースではパスワード入力が無駄になるが、普段どおり自動で最後まで進むことを優先する

## 注意点

- ラベルの取り出しは `softwareupdate -l` の出力形式に依存する
  - 形式が変わって取得できなくなっても、自動的に `xcode-select --install` へフォールバックするためインストール自体は止まらない
- bash の `EXIT` trap は 1 つしか登録できないため、一時ファイルの削除は `request_admin_privileges` 側の trap にまとめている
  - `install.sh` に別の終了時処理を足すときは、既存の `trap` を上書きせず追記する
