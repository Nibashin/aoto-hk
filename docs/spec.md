# aoto-hk 仕様

キーボード割り当てとマウスジェスチャーを 1 つのパッケージにまとめ、どの PC にも同じ手順で入れられるようにする。
このファイルが仕様の正。実装と食い違ったら、どちらかを直す。

## 原則

1. **管理者権限なしで導入できる**。インストーラーもレジストリの書き換えも必須にしない。
2. **起動点は 1 つ**（`main.ahk`）。自動起動に登録するのもこの 1 件だけ。
3. **設定はテキストが正**。設定画面で編集して自動生成する方式は使わない。AI エージェントが読み書きする。
4. **秘密の文字列をリポジトリに書かない**。このリポジトリは公開されている。
5. **いつでも元に戻せる**。毎日使う道具なので、切り替えのたびに戻す手段を残す。

## 段階

| 段階 | 内容 | 状態 |
|---|---|---|
| 1 | 土台（起動・プロファイル・導入スクリプト）とキーボード割り当ての v2 移行 | 実装済み |
| 2 | 自作ジェスチャーエンジンと、今の共通ジェスチャーの移行 | 実装済み、実機確認待ち |
| 3 | 操作ログの記録と、登録すべきジェスチャーの提案 | 未着手 |

ジェスチャーは既定で `main.ahk` の中で動かす。従来の MouseGestureL は切り戻し用に残す。

## 構成

```
main.ahk             唯一の起動点
core/                設定の読み込み、対象外ウィンドウの判定、IME 制御、トレイメニュー
keyboard/keys.ahk    無変換・変換まわりのキー割り当て
profiles/            PC ごとの設定（_common.ini と、home.ini / work.ini）
setup/               install.ps1 / doctor.ps1 / update.ps1 / uninstall.ps1
tests/selftest.ahk   自己診断（キーやマウスに触れない部分のテスト）
docs/                仕様と作業記録
gestures/            共通・アプリ別・プロファイル別のジェスチャー
MouseGestureL/       従来のジェスチャー（実機確認後に archive/ へ移す）
archive/             使っていない旧スクリプト
runtime/             AutoHotkey 本体を置く場所（Git 対象外）
local/               その PC だけの状態・設定・ログ（Git 対象外）
```

## 実行環境

- AutoHotkey **v2.0**。`setup/install.ps1` が次の順で探す。
  1. `runtime\AutoHotkey64.exe`
  2. インストール済みの `C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe`
  3. どちらもなければ、公式の GitHub リリースから版を固定した zip を `runtime/` に取得し、SHA-256 を照合する。
- AutoHotkey の実行ファイルにはデジタル署名がない。署名のないプログラムを禁止している PC では動かない。
- ファイルの文字コードは UTF-8。`setup/*.ps1` だけは BOM 付き UTF-8（Windows PowerShell 5.1 が日本語を読めるようにするため）。

## 起動

- スタートアップフォルダに `aoto-hk.lnk` を 1 本置く。中身は「AutoHotkey 本体 ＋ `main.ahk`」。
- プロファイルで `ui_access=1` の場合、`main.ahk` は自分自身を UI アクセス版（`AutoHotkey64_UIA.exe`）で起動し直す。
  管理者として動いているウィンドウの上でもキー割り当てが効くようになる。管理者として動くわけではない。
  UI アクセス版は AutoHotkey を Program Files にインストールした PC にしかない。なければ通常版のまま動く。
- 二重起動したときは、後から起動した方が前のものを終了させる。
- 落ちたときの自動復帰はしない。

## プロファイル

設定は次の順に読み込み、後のものが前のものを上書きする。

1. `profiles/_common.ini` … 全 PC 共通
2. `profiles/<名前>.ini` … `home`（自宅）、`work`（貸与 PC）
3. `local/local.ini` … その PC だけ。公開したくない設定もここ

- 使うプロファイルは導入時に指定し、`local/state.ini` に保存する。トレイメニューでいつでも切り替えられる。
- 書式は `[セクション]` と `キー=値`。行頭が `;` の行はコメント。行の途中にコメントは書けない。

| セクション | キー | 意味 |
|---|---|---|
| `modules` | `keyboard` | キーボード割り当てを有効にする |
| `modules` | `gestures` | v2 ジェスチャーを有効にする |
| `modules` | `legacy_mousegesturel` | 従来の MouseGestureL を起動する。gestures とは排他 |
| `legacy` | `ahk_v1` | AutoHotkey v1 の実行ファイルの絶対パス。起動と診断の両方で Program Files より優先する。PC 固有のパスは local/local.ini に書く |
| `startup` | `ui_access` | UI アクセス版で起動する |
| `keyboard` | `side_button_debounce_ms` | マウスのサイドボタンの二重押し防止（ミリ秒）。0 で無効 |
| `passthrough` | 任意の名前 | 前面にある間は割り当てを無効にするウィンドウ |

`core/gestures.ahk` の GestureBook.Load で登録ファイルを読み込む。共通設定を `gestures/@home.ahk` または `gestures/@work.ahk` の G で上書きできる。アプリ別の設定が最優先。

## 対象外ウィンドウ

`[passthrough]` に書いたウィンドウが前面にある間、キー割り当ては無効になる。ゲームと、リモート操作の画面が対象。
リモート操作では、リモート先の PC でも同じパッケージを動かし、手元側は素通しにする。

## キーボード割り当て

- 無変換は `F14` と `vk1D`、変換は `F15` と `vk1C` の両方を受ける。
  レジストリの Scancode Map で F14 / F15 に置き換えている PC でも、置き換えていない PC でも同じ設定で動く。
- 無変換の単押しで IME オフ、変換の単押しで IME オン。
- 変換を押しながらの割り当ては [keyboard/keys.ahk](../keyboard/keys.ahk) の表が正。
- Ctrl と Shift が押しっぱなしになる現象を 250 ミリ秒ごとに見張り、固着していたら解放する。
- サイドボタンの二重押し防止は既定で無効。旧スクリプトでは、設定値を代入する行が実行されない位置にあり、実際には働いていなかった。

## 非常停止

`Ctrl+Alt+F12` で、キー割り当てとジェスチャーをすべて一時停止する。もう一度押すと再開する。トレイメニューからも操作できる。

## ジェスチャー（第 2 段階の仕様）

**切り替えと復旧**

1. `setup/doctor.ps1` が通ったらトレイで「再読込」。同じフォルダの MouseGestureL を終了してから v2 の入力を有効にする。
2. メモ帳で右クリック、選択した文字の ↓ コピーと ↑ 貼り付け、Esc での取り消しを確認する。ブラウザーでは ← と →、PureRef ではサイドボタン2の ←→ を確認する。
3. 問題があれば Ctrl+Alt+F12 で一時停止。`local/local.ini` の `[modules]` に `gestures=0` と `legacy_mousegesturel=1` を別の行に書く。v1 が必要。プロジェクト直下で `powershell -NoProfile -ExecutionPolicy Bypass -File setup\doctor.ps1 -BeforeStart` を通し、再読込後に通常の診断を行う。

**エンジン**
- AutoHotkey v2 で自作し、`main.ahk` と同じプロセスで動かす。
- 4 方向、移動 40 ピクセルで 1 ストローク、最大 4 ストローク、時間切れなし。
- 対象はカーソルの下のウィンドウ。開始時に前面へ出す。
- 動かさずに離せば通常のクリック。`Esc` で取り消し。未登録の形は何もしない。
- 起点：右ボタン、中ボタン、サイドボタン、任意のキー（F2・F17 など）、右ボタン＋左クリック、右ボタン＋ホイール。
- **Alt を押しながらの右ドラッグは、ジェスチャーにせずアプリへそのまま渡す。**
- 操作中は、入力中の矢印・一致した動作名・そこから続けられる候補を表示する。

**登録**
- `gestures/default.ahk` が全アプリ共通。アプリ別は `gestures/<アプリ名>.ahk` に 1 ファイルずつ。
- 単純なものは 1 行：`G("RB", "←", "戻る", "!{Left}")`。複雑なものは関数で書く。
- 修飾キーは起点の一部として書く：`G("Ctrl+RB", "↓", …)`。
- 起点は RB、MB、X1B、X2B またはキー名。修飾キーは Ctrl、Shift、Alt、Win の順。登録のない起点は素通し。右ボタンとの組み合わせは方向の代わりに LB、WheelUp、WheelDown を指定する。
- `GApp({exe: "example.exe", cls: "Example", title: "編集"}, false)` は指定した条件をすべて満たす窓に適用し、共通設定を無効にする。不要な条件は省略できる。関数には対象のウィンドウハンドルを渡す。
- アプリの判定は、実行ファイル名・ウィンドウクラス・タイトルの一部。アプリ別が共通より優先。
  アプリ側で「共通ジェスチャーを適用しない」を指定できる。
- ジェスチャーからアプリを起動するときは、通常の権限で起動する（`core/shellrun.ahk`）。

**移行**
- 移すもの：右ボタンの共通ジェスチャーと、アプリ別の上書き（Claude、Gemini、Git Bash、Excel、PureRef）。
- 移さないもの：ZBrush 用（中ボタン・F2・F17）。`archive/` に保管し、使うときに移す。
- 捨てるもの：「メール」「ヤフー」の 2 件、空の枠、Internet Explorer 用の設定、MouseGestureL 自体を操作するもの。
- 右ボタン↑の修飾キー分岐は未使用のため廃止。Ctrl＋右ボタン↓は Ctrl+Alt+F を送る。
- ZBrush の旧設定は `archive/ZBrush-gestures.ini` に保存。quickAI の現行 trigger.ahk の呼び出しには v1 が必要。

## AI エージェントの運用

手順は [AGENTS.md](../AGENTS.md) に書く。要点は次のとおり。

- 設定を変えたら `setup/doctor.ps1` で検証し、通ってから再読込する。
- 初回起動や移設時は `install.ps1 -NoStart` で登録後、`doctor.ps1 -BeforeStart` で起動前の検証を行う。通ったら起動し、通常の `doctor.ps1` でプロセスも確認する。
- 変更ごとにコミットする。プッシュは頼まれたときだけ。
- 秘密の文字列（パスワード、トークン、個人を特定できる情報）を書かない。必要なら `local/` に置く。

## PC 間の同期

トレイメニューの「更新を取り込む」（`setup/update.ps1`）。

1. GitHub から取得する。
2. 取得した版を一時フォルダに展開し、構文を検証する。
3. 検証に通ったときだけ取り込み、再読込する。通らなければ今の版のまま動き続ける。

## リポジトリの外にある前提

| もの | 必須か | 備考 |
|---|---|---|
| Scancode Map（無変換→F14、変換→F15） | 不要 | あってもなくても動く |
| Logicool G HUB のボタン割り当て | 任意 | 自動化できない。必要になったら `docs/devices/` に記録する |
| 3Dconnexion のボタン割り当て | 任意 | ZBrush 用。[left_hand_numpad_ahk_workflow.md](left_hand_numpad_ahk_workflow.md) を参照 |
| Clibor | 任意 | 一部のジェスチャーが呼び出す |
| quickAI | 任意 | 別リポジトリ。なければ該当ジェスチャーが通知を出すだけ |

## 未検証のこと

- 無変換・変換を `vk1D` / `vk1C` で直接受ける経路。Scancode Map のない PC での確認が必要。
- AutoHotkey 本体をダウンロードする経路（`install.ps1`）。AutoHotkey が入っていない PC での確認が必要。
