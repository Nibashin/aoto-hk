# aoto-hk

Windows のキーボード割り当てとマウスジェスチャーをまとめたパッケージ（AutoHotkey v2）。

- 無変換・変換キーを使った IME 切り替えと、vim 風のカーソル移動
- 右ドラッグのマウスジェスチャー（v2、入力候補の表示とアプリ別の設定に対応）
- PC ごとの設定をプロファイルで切り替え
- 管理者権限なしで導入できる

## 導入

クローンしたフォルダの **`setup.cmd` をダブルクリック**し、初回は `1`（自宅 PC）か `2`（貸与 PC）を選ぶ。
AutoHotkey v2 の準備、ログオン時の自動起動、`Ctrl+Alt+F11` の登録、診断、起動まで行う。
クローンだけでは Windows に登録されない。

PowerShell からクローンと導入を続けて行う場合は、次の 1 行を実行する。

```powershell
git clone https://github.com/Nibashin/aoto-hk.git; if ($LASTEXITCODE -eq 0) { .\aoto-hk\setup.cmd }
```

プロファイルを指定して導入する場合は、クローンしたフォルダで次を実行する。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File setup\install.ps1 -ProfileName home
```

`-ProfileName` は `home`（自宅 PC）か `work`（貸与 PC）。

## 使い方

| キー | 動作 |
|---|---|
| `Ctrl+Alt+F11` | aoto-hk が終了していれば起動し、起動中なら終了する |
| `Ctrl+Alt+F12` | 起動したまま、キー割り当てとジェスチャーを一時停止・再開する |

以前の版から更新した PC では、次のコマンドを一度実行すると起動・終了キーを登録できる。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File setup\install.ps1 -NoStart
```

Chrome リモート デスクトップで Mac に接続中は、F14＋F15 で [Mac 用のキーとジェスチャー](docs/remote_mac.md) を切り替えられる。

右ボタンを押しながら 40px 以上動かし、離して実行する。← で戻る、→ で進む、↓ でコピー、↑ で貼り付け。
↓ の後に左右へ曲がる場合は、横幅160px未満ならコピーのまま。160px以上で ↓← は Enter、↓→ は切り取りになる。
同じ方向に長く動かすと、横 800px・縦 500px で 2 本目の矢印が付く。Esc で取り消せる。

矢印が出たら、ボタンを押したまま約 0.25 秒止めると続きの候補が出る。
たとえば → なら →→（Enter）や →↓（Shift+Enter）などが並ぶ。動かすと一覧は閉じる。
F1 でも表示を切り替えられる。待ち時間は `local/local.ini` の `[gestures]` に
`candidate_delay_ms=250` のようにミリ秒で指定する。0 なら F1 のみ。

Alt を押しながらの右ドラッグはアプリに渡す。右ボタンを押したまま左クリックするとウィンドウを閉じる。
[共通の割り当て](gestures/default.ahk) と [切り替え・復旧手順](docs/spec.md#ジェスチャー第-2-段階の仕様) を参照。

`local/local.ini` の `[dontsleep]` に `exe` で DontSleep の絶対パスを指定した PC では、
右ドラッグの ↑→↑ でスリープ防止をオンにし、↓→↓ で「スリープしてください」に切り替える。
操作がない状態が続くと5分でモニターを消灯し、10分で PC をスリープさせる。スリープの60秒前に確認が出る。
↓ の後は右へ 160px 以上動かす。↓→ の段階で離すと切り取りになる。

右ドラッグの **↑↓↑** で aoto-hk の設定を診断し、問題がなければ再読込する。↑↓ で離すと「すべて選択」になる。

トレイアイコンのメニューからも操作できる。

| メニュー | 内容 |
|---|---|
| プロファイル | 自宅用／貸与 PC 用の切り替え |
| 再読込 | 設定を読み直す |
| 一時停止／再開 | すべての割り当てを止める。`Ctrl+Alt+F12` でも同じ |
| 更新を取り込む | GitHub の最新版を検証してから取り込む |
| 状態チェック | 正しく導入されているか確認する |

## 文書

- [docs/spec.md](docs/spec.md) … 仕様
- [AGENTS.md](AGENTS.md) … AI エージェント向けの導入・変更手順
