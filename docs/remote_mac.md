# Chrome リモート サポートで Mac を操作する

## 初回の接続と確認

1. Windows の Chrome で [リモート サポート](https://remotedesktop.google.com/support) を専用ウィンドウで開く。会社で許可された接続方法を使う。Mac の画面が表示されてから設定する。
2. 接続中のサイドパネルでキーマッピングが利用できれば、Windows 側の **ControlLeft → MetaLeft** を設定する。ControlRight と AltLeft はそのままにする。すでに左 Ctrl が Mac の ⌘ として働く環境では追加しない。全画面にし、システムキーやショートカットをリモートに送る設定があれば有効にする。設定の有無と保存範囲は実機で確認する。他の接続でも変換が残る場合は解除するか専用の Chrome プロファイルを使う。
3. Mac のテキストエディットで短い文字列を入力し、左 Ctrl+A で全選択できるか確認する。右 Ctrl+↑ で Mission Control が開き、もう一度押すと閉じることも確認する。Windows 側の Chrome が反応したら、キー転送を確認してから進む。
4. リモート画面内をクリックし、**F14 と F15 を同時押し**する。Mac ON が表示され、Windows IME をオフにする。Mac の日本語入力には標準の日本語入力ソースを想定。Windows IME は解除時に自動復元しない。
5. RB ←→、MB ↑、MB ↓、MB ←/→ を試す。左右移動には隣の操作スペースが必要。次に F15+C、F15+P、F14 単押し、F15 単押しを試す。英数・かなは未変換の文字がない状態で確認する。
6. 同じウィンドウで再度同時押しすると Mac OFF。切断前に解除するか、専用ウィンドウを閉じる。Windows に切り替えるときは Win+Tab またはタスクバーを使う。

## 適用範囲と設計

- F13_14_20251116.ahk が前面の Chrome ウィンドウを一つ登録する。別ウィンドウを登録すると以前の登録を解除する。
- MacRemote.ahk はウィンドウのプロパティと非表示の所有ウィンドウを使い、MouseGestureL と登録状態を共有する。タイトルはメモリ内のみ。登録した HWND、タイトル、前面ウィンドウが一致する間だけ有効。MouseGestureL はジェスチャー対象の HWND も照合する。登録は再起動後に持ち越さない。
- タイトルの変化で一時停止し、元に戻ると再開する。表示タイトルが変わったままなら一度解除して再登録する。同じタイトルのタブ、接続終了、ブラウザ内のアドレスバーやサイドパネルのフォーカスは識別できない。専用ウィンドウは単一タブで運用する。
- Chrome 側のキーマッピングは AHK の ON/OFF とは独立。AHK の送信では左 Ctrl を ⌘、右 Ctrl を Control として明示し、押した順と逆順で離す。Mac へのソフト追加、接続コードの保存、クリップボード同期設定の変更は行わない。
- MouseGestureL.ini の RemoteMac は既定動作を除外する。未割り当ての Windows 用操作を抑え、MG_User.ahk から共通処理を読み込む。MG_Config.ahk は MG_Edit.ahk /ini2ahk で再生成する。重複した MB_L_ は先に出る MB_L に登録済み。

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

## ローカル検証

AutoHotkey v1 Unicode で tests\MacRemote.ahk を実行する。非表示ウィンドウで登録・解除・切替を検証し、キー列を比較する。外部アプリへの入力送信は行わない。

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

Spotlight、編集、入力切替は対象外。時間は MacRemote.ahk の MacPausePointer 内の pauseMs で一括変更する。

MB の実機テストでは530msで停止が再発し、550msでは時々再発した。560msでは再発しなかったため、少し余裕を持たせて570msを採用した。原因は未確定。
