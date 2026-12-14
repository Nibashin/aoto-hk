# AGENTS.md

AI エージェント向けの手順書。このリポジトリは、Windows のキーボード割り当てとマウスジェスチャーを管理する。
仕様は [docs/spec.md](docs/spec.md) が正。作業の前に読むこと。

## 守ること

1. **秘密の文字列を書かない。** このリポジトリは公開されている。パスワード、トークン、個人を特定できる情報は、
   どのファイルにも書かない。必要なら `local/`（Git 対象外）に置く。
2. **コミットまで行い、プッシュは頼まれたときだけ。** コミットメッセージは日本語で書く。
3. **検証に通してから再読込する。** `setup\doctor.ps1` が NG を出す状態で再読込や起動をしない。
4. **毎日使う道具を壊さない。** 動いている設定を変える前に、戻す手段があることを確かめる。
5. **管理者権限を前提にしない。** レジストリの書き換えやインストーラーの実行が必要な変更は、先に利用者へ相談する。

## 新しい PC への導入

```powershell
git clone https://github.com/Nibashin/aoto-hk.git
cd aoto-hk
powershell -NoProfile -ExecutionPolicy Bypass -File setup\install.ps1 -ProfileName work
```

- `-ProfileName` は `home`（自宅 PC）か `work`（貸与 PC）。どちらか分からなければ利用者に聞く。
- AutoHotkey が入っていなければ、公式リリースから `runtime\` に取得する（SHA-256 を照合する）。
  ダウンロードが禁止されている PC では、利用者に相談する。
- 最後に `doctor.ps1` が走る。**すべて OK になれば導入完了。**
- 自動化できない設定（マウスや 3Dconnexion のボタン割り当てなど）は `docs/spec.md` の
  「リポジトリの外にある前提」にある。必要なものだけ利用者に伝える。

元に戻すとき：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File setup\uninstall.ps1 -RestoreLegacy
```

## 設定を変える

| 変えたいもの | 編集するファイル |
|---|---|
| 変換を押しながらのキー割り当て | [keyboard/keys.ahk](keyboard/keys.ahk) の `LAYER` の表 |
| 機能のオン／オフ、対象外にするウィンドウ | `profiles/_common.ini`、`profiles/home.ini`、`profiles/work.ini` |
| その PC だけの設定、公開したくない設定 | `local/local.ini`（Git 対象外。なければ作る） |
| ジェスチャー | `gestures/default.ahk` と `gestures/<アプリ名>.ahk`。新しいファイルは `core/gestures.ahk` の Load に追加 |

手順：

1. ファイルを編集する。
2. 検証する。
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File setup\doctor.ps1
   ```
3. OK なら、利用者にトレイメニューの「再読込」を選んでもらう（キーボードを使っている最中に勝手に再読込しない）。
4. コミットする。プッシュはしない。

## 検証の中身

`setup\doctor.ps1` は次を確かめる。終了コード 0 ですべて OK。

- AutoHotkey v2 があるか、プロファイルが設定されているか
- `main.ahk` の構文（`/validate`。スクリプトは実行されない）
- 自己診断（`tests\selftest.ahk`。キーやマウスに触れない部分のテスト）
- 起動処理の試運転（`main.ahk /smoke`。起動処理を通しで実行してすぐ終了する）
- 文字コード、自動起動の登録、動作中のプロセス

機能を足したら、`tests\selftest.ahk` にも確認を足す。

## 書くときの注意

- AutoHotkey は **v2** の文法で書く。v1 の文法（`Send, ^c` など）は `MouseGestureL/` と `archive/` の中だけ。
- AutoHotkey は大文字と小文字を区別しない。クラス名と同じ名前の変数を作らない（`menu` と `Menu` など）。
- ファイルは UTF-8。**`setup\*.ps1` は BOM 付き UTF-8**。BOM が落ちると Windows PowerShell 5.1 で日本語が化ける
  （`doctor.ps1` が検出する）。
- Git Bash から AutoHotkey を呼ぶと、`/validate` のようなオプションがパスに書き換えられる。PowerShell から呼ぶ。
- 実行時エラーはダイアログで止まる。エージェントが起動確認をするときは、`main.ahk` を直接起動せず `/smoke` を使う。
- `MouseGestureL/` と `archive/` は従来のコード。第 2 段階で置き換えるので、必要がなければ触らない。

## 今の段階

第 2 段階の v2 ジェスチャーを実装済み。実機確認までは切り戻し用に MouseGestureL を残す。
続きは `docs/spec.md` の「段階」と「ジェスチャー（第 2 段階の仕様）」を参照。
