# Chrome リモート デスクトップで Mac を操作する（AutoHotkey v2）

1. Windows 側で v2 のキーボードとジェスチャーを有効にする。Chrome の専用ウィンドウを開き、リモート サポートで Mac に接続する。
2. 接続中のサイドパネルで「システムキーを送信する」を有効にし、ControlLeft を MetaLeft に割り当てる。ControlRight は変更しない。Chrome の設定は Mac モード解除後も残る場合がある。
3. Mac の画面をクリックして F14 と F15（無変換と変換）を同時押しする。Mac ON と表示され、Windows の IME がオフになる。解除も同じ操作で Mac OFF。IME は自動復元しない。
4. 下の「Mac 側の Mission Control 設定」で4項目を設定する。以前 v1 で設定した場合はそのまま使える。

登録した Chrome ウィンドウが前面かつタイトルが一致する間だけ有効。登録は1つまでで、ウィンドウを閉じた場合と再読込後は再登録が必要。同名のタブ、アドレスバー、サイドパネルは識別できないため、専用ウィンドウで使用する。登録していないリモート画面は従来の対象外設定に従う。

Ctrl+Alt+F8 で Windows 側のカーソルに水色のリングを表示・非表示にする。Ctrl+Alt+Shift+F8 でリングを終了する。初期状態は非表示。

## キーボード

| 操作 | Mac への入力 |
|---|---|
| F14 / F15 単押し | Control+Shift+セミコロン / Control+Shift+J |
| F15+M | Control+Shift+9（Mission Control） |
| F15+F | Control+Space（入力ソース切替） |
| F15+H/J/K/L | ←/↓/↑/→（Shift、Alt、左右 Ctrl 対応） |
| F15+W/B | Option+→/←（Shift で選択） |
| F15+0/4 | ⌘+←/→（Shift で選択） |
| F15+G / F15+Shift+G | ⌘+↑ / ⌘+↓ |
| F15+X / Shift 併用 | Backspace / Delete |
| F15+O / Shift 併用 | Enter / Shift+Enter |
| F15+U/R/C/P/T | ⌘+Z / ⌘+Shift+Z / ⌘+C / ⌘+V / ⌘+T |
| Alt+Tab / Shift 併用 | ⌘+Tab / ⌘+Shift+Tab を1回送る |

## ジェスチャー

RB は右ボタン、MB はホイール押し込み。押したまま順に動かして離す。

| 操作 | Mac の動作 | 送信先でのキー |
|---|---|---|
| RB ← / RB → | 戻る / 進む | ⌘+[ / ⌘+] |
| RB ↑ / RB ↓ | 貼り付け / コピー | ⌘+V / ⌘+C |
| RB ↑↓ / RB ↓→ | 全選択 / 切り取り | ⌘+A / ⌘+X |
| RB →→、RB ↓← / RB →↓ | 確定 / 改行 | Enter / Shift+Enter |
| RB ←→、MB ↑ | Mission Control | Control+Shift+9 |
| RB ←↓、MB ↓ | App Exposé | Control+Shift+8 |
| RB ↑←、MB ← | 左の操作スペース | Control+Shift+6 |
| RB ↑→、MB → | 右の操作スペース | Control+Shift+7 |
| RB →←、MB →← | 直前のアプリ | ⌘+Tab |
| RB →↑ | 同一アプリ内の切替 | ⌘+@（JIS 想定） |
| MB ↑↓ | デスクトップ表示 | F11 |
| MB ↓↑ | Spotlight | ⌘+Space |
| MB ←→ | フルスクリーン切替 | Control+⌘+F |

トラックパッド相当の機能をショートカットで呼び出す。連続的なスワイプやピンチ操作は送らない。記号キーはキーボード配列、F11 や Tab は Chrome 側のキー転送、画面移動は macOS 側のショートカット設定に依存する。F11 で手元の Chrome が全画面になる場合は同じ操作で戻し、転送設定を確認する。

## リモート接続時の切り分け

- F15+F は F を離すまで繰り返しを抑止し、右 Ctrl と Space の送信に間隔を設ける。前の入力ソースとの切り替えなので、英数・かなの直接指定とは異なる。

### Mac 側の Mission Control 設定

「システム設定」→「キーボード」→「キーボードショートカット」→「Mission Control」で次の4項目を設定する。右端のキー表示をダブルクリックし、Mac モードで対応するジェスチャーを実行するか、右 Ctrl+Shift と上段の数字を押す。登録後は「完了」を押す。Mac 本体のキー割り当ても変わるため、戻す場合は該当する4項目だけ元のキーに戻す。

| 項目 | 新しいキー | 登録に使える操作 | 元のキー |
|---|---|---|---|
| Mission Control | ⌃⇧9 | F15+M または MB ↑ | ⌃↑ |
| アプリケーションウインドウ | ⌃⇧8 | MB ↓ | ⌃↓ |
| 左の操作スペースに移動 | ⌃⇧6 | MB ← | ⌃← |
| 右の操作スペースに移動 | ⌃⇧7 | MB → | ⌃→ |

操作スペースが1つなら、Mission Control の画面上部にある「＋」でデスクトップを追加してから右移動、左移動の順で確認する。

### 画面切り替え時に約2秒入力できなくなる場合

Mac モードでは、次の操作を即時送信した後、Windows のマウス移動だけを約570ms止める。クリックとキー入力は制限しない。対象画面から離れると早めに解除する。

- Mission Control、App Exposé、左右の操作スペースへの移動（RB、MB、Mission Control の F15+M）
- デスクトップ表示、フルスクリーン切替（MB）
- アプリ切替、同一アプリ内のウィンドウ切替（該当する RB、MB、Alt+Tab、Alt+Shift+Tab）

Spotlight、編集、入力切替は対象外。時間は core/remote_mac.ahk の RemoteMac.pauseMs で一括変更する。

一覧からクリックや Esc で戻ると約2秒入力できないことがある。v1 で改善しなかったクリックの保留・再送や座標復元は行わない。
