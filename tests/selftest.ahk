#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon

; ==============================================================================
; 自己診断。キーやマウスには触れず、画面にも何も出さない部分だけを確かめる。
; setup\doctor.ps1 から呼ばれる。結果は標準出力へ、失敗があれば終了コード 1。
;   AutoHotkey64.exe /ErrorStdOut=UTF-8 tests\selftest.ahk
; ==============================================================================

SetTitleMatchMode 2

#Include ..\core\config.ahk
#Include ..\core\instance.ahk
#Include ..\core\legacy.ahk
#Include ..\core\gestures.ahk
#Include ..\core\gesture_input.ahk
#Include ..\core\context.ahk
#Include ..\core\remote_mac.ahk
#Include ..\core\ime.ahk
#Include ..\core\shellrun.ahk
#Include ..\keyboard\keys.ahk

; Legacy が参照する本体の代役。テストでは実際の起動処理を呼ばない。
class App {
    static IsUiAccess := false
    static reloadRequested := false
    static RequestReload(*) {
        this.reloadRequested := true
    }
    static Warn(message) {
        Expect(false, message)
    }
}

; 無人診断ではエラーをダイアログで止めず、doctor に返す。
OnError(SelfTestError)
SelfTestError(err, *) {
    FileAppend("FAIL " err.Message " (" err.File " " err.Line " 行目)`n", "*", "UTF-8")
    ExitApp(1)
}

failures := 0

Expect(condition, name) {
    global failures
    if !condition
        failures += 1
    FileAppend((condition ? "ok   " : "FAIL ") name "`n", "*", "UTF-8")
}

; --- 起動・終了: 本物の代わりに入力を一切扱わないテスト用スクリプトを使う ----
temp := A_Temp "\aoto-hk-selftest-" ProcessExist() "-" A_TickCount
DirCreate(temp "\profiles")
DirCreate(temp "\local")
dummy := temp "\test instance.ahk"
FileAppend('
(
#Requires AutoHotkey v2.0
#NoTrayIcon
#SingleInstance Off
A_TrayMenu.Delete()
OnExit((reason, *) => FileAppend(reason, A_ScriptDir "\exit.txt"))
SetTimer(() => ExitApp(1), -8000)
FileAppend("ready", A_ScriptDir "\ready.txt")
)', dummy, "UTF-8-RAW")
Expect(AppInstance.Switch(dummy), "停止中なら起動する")
Loop 100 {
    if FileExist(temp "\ready.txt")
        break
    Sleep 20
}
Expect(AppInstance.Others(dummy " - AutoHotkey").Length = 1, "テスト用の本体を検出する")
Expect(!AppInstance.Others(dummy ".bak - AutoHotkey").Length, "別のパスのスクリプトは対象外")
Expect(!AppInstance.Switch(dummy), "起動中なら終了する")
Expect(FileExist(temp "\exit.txt") && FileRead(temp "\exit.txt") = "Menu", "トレイの終了と同じ後処理が走る")
Expect(A_TitleMatchMode = 2 && !A_DetectHiddenWindows, "切り替え後にウィンドウの検索設定を戻す")

; --- 設定の読み込み: 一時フォルダに設定一式を作って確かめる --------------------
; setup.cmd で選べる両プロファイルを、PC 固有の local.ini がない状態で確認する。
Config.root := temp
for initial in ["home", "work"] {
    FileCopy(A_ScriptDir "\..\profiles\" initial ".ini", temp "\profiles\" initial ".ini")
    Config.SetActiveProfile(initial)
    Expect(Config.ReadActiveProfile() = initial, "初回セットアップの選択を読み戻せる: " initial)
    FileDelete(temp "\profiles\" initial ".ini")
}
FileAppend("; コメント`n[modules]`nkeyboard=1`nlegacy_mousegesturel=0`n`n[passthrough]`nremote=Chrome リモート デスクトップ`ngame=ahk_class Foo`n", temp "\profiles\_common.ini", "UTF-8-RAW")
FileAppend("[modules]`nlegacy_mousegesturel=1`n[passthrough]`ngame=`n", temp "\profiles\alpha.ini", "UTF-8-RAW")
FileAppend("[modules]`nkeyboard=0`n", temp "\profiles\beta.ini", "UTF-8-RAW")
FileAppend("[extra]`nKey With Space = 値 = そのまま `n", temp "\local\local.ini", "UTF-8-RAW")

; 実行ファイルの探索だけを検証し、起動はしない。
FileAppend("[legacy]`nahk_v1=" A_AhkPath "`n", temp "\local\local.ini", "UTF-8-RAW")
Config.SetActiveProfile("alpha")
Config.Load()
Expect(Legacy.FindV1() = A_AhkPath, "local.ini で指定した実行ファイルを優先する")

Expect(Config.profile = "alpha", "使用中のプロファイルを保存して読み戻せる")
Expect(Config.Enabled("keyboard"), "共通設定の値が読める")
Expect(Config.Enabled("legacy_mousegesturel"), "プロファイルが共通設定を上書きする")
Expect(Config.Get("passthrough", "remote") = "Chrome リモート デスクトップ", "日本語の値が化けない")
Expect(Config.Get("extra", "key with space") = "値 = そのまま", "local.ini が読める（キーは大文字小文字を区別せず、値の = は保つ）")
Expect(Config.Get("none", "none", "既定") = "既定", "ない項目は既定値を返す")

names := ""
for name in Config.Profiles()
    names .= name ","
Expect(names = "alpha,beta,", "プロファイル一覧に _common が入らない")

Config.SetActiveProfile("no-such-profile")
Config.Load()
Expect(Config.profile = "home", "存在しないプロファイル名は home に戻す")

; --- 対象外ウィンドウ ----------------------------------------------------------
Config.SetActiveProfile("alpha")
Config.Load()
Context.Load()
Expect(Context.patterns.Length = 1, "値を空にした対象外ウィンドウは無効になる")
Context.patterns := ["ahk_class AotoHK_Missing_" A_ScriptHwnd]
Expect(!Context.IsPassthrough(), "前面にないウィンドウは対象外と判定しない")
activeClass := ""
try activeClass := WinGetClass("A")
if activeClass != "" {
    Context.patterns.Push("ahk_class " activeClass)
    Expect(Context.IsPassthrough(), "前面のウィンドウを対象外と判定できる")
}

; --- キー割り当ての表 ----------------------------------------------------------
seen := Map()
tableOk := true
for item in Keyboard.LAYER {
    if item.Length < 2 || item[1] = "" || item[2] = "" || seen.Has(item[1])
        tableOk := false
    seen[item[1]] := true
}
Expect(tableOk, "キー割り当ての表に、欠けや重複がない")
Expect(Type(Keyboard.Modifiers()) = "String", "修飾キーの読み取りが動く")

; --- ジェスチャー（実際の入力やアクションの実行はしない） -----------------------
workerPath := A_ScriptDir "\..\core\selection_worker.ahk"
Expect(RunWait('"' A_AhkPath '" /ErrorStdOut /validate "' workerPath '"',, "Hide") = 0, "選択状態の診断プロセスの構文")
Expect(CopyProbe.SelectionName(2) = "yes" && CopyProbe.SelectionName(1) = "no", "非空の選択とカーソルのみを区別")
Expect(CopyProbe.SelectionName(0) = "unknown" && CopyProbe.Selection(0) = "unknown", "判定不可は未選択と区別")
Expect(CopyProbe.Downward(3, 20) && !CopyProbe.Downward(42, 10), "RB↓ の短距離候補")
Expect(CopyProbe.Result(10, 11, 0) = "changed", "コピー直後の更新")
Expect(CopyProbe.Result(10, 10, 1499) = "" && CopyProbe.Result(10, 10, 1500) = "unchanged", "更新待ちと時間切れ")
Expect(CopyProbe.Result(0, 0, 0) = "unknown", "取得不可を未更新と区別")
GestureBook.Load()
plain := {exe: "test.exe", cls: "Window", title: "Test title"}
remoteRb := GestureBook.Resolve("RB", plain, true)
remoteMb := GestureBook.Resolve("MB", plain, true)
Expect(remoteRb.Count = 15 && remoteMb.Count = 8, "Mac 専用の23ジェスチャー")
Expect(!GestureBook.Resolve("MB", plain).Count && !GestureBook.Resolve("Ctrl+RB", plain, true).Count, "Windows と Mac の割り当ては混在しない")
Expect(remoteMb["↑"].label = "Mission Control" && remoteRb["←↓"].label = "App Exposé", "Mac 画面一覧")
Expect(RemoteMac.Sequence(">^<^f") = "{RCtrl down}{LCtrl down}f{LCtrl up}{RCtrl up}", "左右 Ctrl の同時入力")
Expect(RemoteMac.Sequence(">^+9") = "{RCtrl down}{LShift down}9{LShift up}{RCtrl up}", "Mission Control のキー列")
Expect(RemoteMac.Sequence("<^c") = "{LCtrl down}c{LCtrl up}", "Command に変換するのは左 Ctrl")
for item in Keyboard.LAYER
    Expect(RemoteMac.EditKey(item[1], false) != "", "Mac 変換+" item[1])
Expect(RemoteMac.EditKey("h", true, ">^+") = ">^+{Left}" && RemoteMac.EditKey("0", true) = "+<^{Left}", "Mac 修飾キーと選択")
Expect(RemoteMac.EditKey("g", true) = "<^{Down}" && RemoteMac.EditKey("r", false) = "<^+z", "Mac 末尾とやり直し")
Expect(RemoteMac.EditKey("m", false) = ">^+9" && RemoteMac.EditKey("f", false) = ">^{Space}", "Mac 一覧と入力切替")
for keys in [">^+6", ">^+7", ">^+8", ">^+9", "{F11}", ">^<^f", "<^{Tab}", "<^+{Tab}", "<^{sc01A}"]
    Expect(RemoteMac.ScreenAction(keys), "Mac 画面操作 " keys)
Expect(RemoteMac.pauseMs = 570 && !RemoteMac.ScreenAction("<^v") && !RemoteMac.ScreenAction(">^{Space}") && !RemoteMac.ScreenAction("<^{Space}"), "移動制限は画面操作だけ")
ring := MacPointer.Build()
Expect(!DllCall("IsWindowVisible", "Ptr", ring.Hwnd) && (WinGetExStyle(ring.Hwnd) & 0x20), "Mac の位置確認リングは入力を透過")
ring.Destroy()
sessionGui := Gui(, "Remote test")
otherGui := Gui(, "Remote test")
Expect(RemoteMac.Register(sessionGui.Hwnd) && RemoteMac.Registered(sessionGui.Hwnd) && !RemoteMac.Registered(otherGui.Hwnd), "同じタイトルでも登録した窓だけ")
Expect(!remoteMb["↑"].action.Call(sessionGui.Hwnd), "非アクティブなら送信しない")
sessionGui.Title := "Other tab"
Expect(!RemoteMac.Registered(sessionGui.Hwnd), "別タブで停止")
sessionGui.Title := "Remote test"
Expect(RemoteMac.Registered(sessionGui.Hwnd), "元のタブで復帰")
RemoteMac.Clear()
Expect(!RemoteMac.Registered(sessionGui.Hwnd), "登録解除")
sessionGui.Destroy()
otherGui.Destroy()
defaults := GestureBook.Resolve("RB", plain)
Expect(defaults.Count = 22 && defaults["←"].action = "!{Left}", "右ボタン共通設定")
reloadPath := GesturePath(0, 0, "RB")
for y in [-80, 80, -80]
    reloadPath.Move(0, y)
Expect(reloadPath.path = "↑↓↑" && defaults["↑↓"].action = "^a", "再読込と途中のすべて選択を区別")
defaults["↑↓↑"].action.Call(0)
Expect(App.reloadRequested && !remoteRb.Has("↑↓↑"), "Windows の右ドラッグ ↑↓↑ で本体に再読込を依頼")
Expect(!defaults.Has("↑→↑") && !defaults.Has("↓→↓"), "DontSleep 未設定の PC では電源操作を登録しない")
; テスト用の設定だけで経路と候補を確認する。PC のスリープは実行しない。
Config.data["dontsleep"] := Map("exe", temp "\missing\DontSleep_x64.exe")
GestureBook.Load()
powerEntries := GestureBook.Resolve("RB", plain)
for sign, arrow in Map(-1, "↑", 1, "↓") {
    powerPath := GesturePath(0, 0, "RB")
    powerPath.Move(0, 40 * sign)
    powerPath.Move(160, 40 * sign)
    expected := arrow "→" arrow
    Expect(InStr(powerPath.Hint(powerEntries, true), expected), "電源操作を途中の候補に表示 " expected)
    powerPath.Move(160, 80 * sign)
    Expect(powerPath.path = expected && powerEntries.Has(expected) && IsObject(powerEntries[expected].action), "電源操作の経路 " expected)
    Expect(!GestureBook.Resolve("RB", plain, true).Has(expected), "Mac モードでは電源操作を除外 " expected)
}
Expect(powerEntries["↓→"].action = "^x" && InStr(powerEntries["↓→↓"].label, "無操作"), "切り取りと無操作時のスリープを区別")
Expect(GestureActions.DontSleepArgs(false) = "-bg please_sleep_mode=0 block_standby=1 enable=1", "↑→↑ はスリープ防止")
sleepArgs := GestureActions.DontSleepArgs(true)
Expect(InStr(sleepArgs, "enable=1 please_sleep_mode=1") && InStr(sleepArgs, "monitor_mode_slep_sec=300 computer_mode_slep_sec=600")
    && InStr(sleepArgs, "upcoming_slep_message=1 upcoming_slep_message_sec=60"), "↓→↓ は無操作5分で消灯、10分でスリープ、60秒前に確認")
for pleaseSleep in [false, true] {
    missingReported := false
    try GestureActions.StartDontSleep(pleaseSleep)
    catch as err
        missingReported := InStr(err.Message, "DontSleep が見つかりません")
    Expect(missingReported, "どちらのモードも DontSleep が見つからなければ通知用エラーを返す")
}
Config.data.Delete("dontsleep")
GestureBook.Load()
Expect(!defaults.Has("←↑→↓") && !defaults.Has("→↑←↓"), "廃止した操作は登録しない")
Expect(GestureBook.Resolve("Ctrl+RB", plain)["↓"].action = "^!f", "Ctrl+右ボタンの下方向")
Expect(!GestureBook.Resolve("Ctrl+RB", plain).Has("↑"), "未使用の上方向の分岐は移行しない")
Expect(GestureInput.Origin("RB", true, false, true, false) = "", "Alt と右ボタンは素通し")
Expect(GestureInput.Origin("RB", true, false, false, false) = "Ctrl+RB", "修飾キーを起点に含める")
Expect(GestureBook.Matches({title: "title"}, plain), "タイトルの部分一致")
claudeRules := GestureBook.Resolve("RB", {exe: "claude.exe", cls: "", title: ""})
Expect(claudeRules["←"].action = "^!{Left}" && claudeRules["↑"].action = "^v", "Claude の上書きと共通設定")
Expect(GestureBook.Resolve("RB", {exe: "Gemini.exe", cls: ""})["↑↑"].action = "^+d", "Gemini")
Expect(GestureBook.Resolve("RB", {exe: "", cls: "mintty"})["↑"].action = "+{Insert}", "Git Bash")
Expect(GestureBook.Resolve("RB", {exe: "", cls: "XLMAIN"})["→↓"].action = "!{Enter}", "Excel")
pure := {exe: "PureRef.exe", cls: ""}
Expect(!GestureBook.Resolve("RB", pure).Count && GestureBook.Resolve("X2B", pure)["←→"].action = "#{Tab}", "PureRef では共通操作を無効化")
for sign, arrow in Map(-1, "←", 1, "→") {
    copyTrack := GestureInput.NewSession("RB", 0, defaults, 0, 0).track
    copyTrack.Move(0, 40)
    Expect(copyTrack.path = "↓", "RB↓ は40pxでコピー")
    for width in [40, 80, 100, 122, 150, 152, 159]
        copyTrack.Move(sign * width, 40)
    Expect(copyTrack.path = "↓" && copyTrack.sidePx = sign * 159, "RB↓" arrow " は159pxまでコピー")
    copyTrack.Move(sign * 160, 40)
    Expect(copyTrack.path = "↓" arrow, "RB↓" arrow " は160pxで確定")
}
copyTrack := GesturePath(0, 0, "RB")
copyTrack.Move(0, 50)
copyTrack.Move(-75, 50)
copyTrack.Move(75, 50)
Expect(copyTrack.path = "↓", "左右の往復距離は合計しない")
copyTrack.Move(0, 100)
copyTrack.Move(0, 60)
Expect(copyTrack.path = "↓↑", "RB↓↑ は40pxのまま")
for origin in ["MB", "Ctrl+RB", "X2B"] {
    otherTrack := GesturePath(0, 0, origin)
    otherTrack.Move(0, 40)
    otherTrack.Move(40, 40)
    Expect(otherTrack.path = "↓→", origin " の方向転換は40pxのまま")
}
copySession := GestureInput.NewSession("RB", 0, defaults, 0, 0)
copySession.track.Move(0, 40)
Expect(GestureActions.copyPressMs = 25 && GestureActions.IsLocalCopy(copySession, defaults["↓"].action), "Windows RB↓ の Ctrl+C は25ms押す")
Expect(!GestureActions.IsLocalCopy(copySession, "^{Insert}"), "Git Bash のコピーは変更しない")
copySession.remote := true
Expect(!GestureActions.IsLocalCopy(copySession, "^c"), "Mac の送信方法は変更しない")
copySession.remote := false
copySession.track.Move(160, 40)
Expect(!GestureActions.IsLocalCopy(copySession, "^c"), "RB↓ 以外の押下時間は変更しない")
stroke := GesturePath(-100, 0)
stroke.Move(-100, -39)
Expect(stroke.path = "", "40px 未満はクリック")
stroke.Move(-100, -40)
Expect(stroke.path = "↑" && stroke.Hint(defaults) = "↑ : 貼り付け" && InStr(stroke.Hint(defaults, true), "↑↑→"), "40px で一致を表示し F1 で候補を表示")
for arrow in ["→", "←", "↑", "↓"] {
    candidates := GestureCandidates(250)
    Expect(!candidates.Update("", 0, 0, 500) && !candidates.visible, "未入力時に候補を自動表示しない")
    Expect(candidates.Update(arrow, 100, 100, 600) && !candidates.visible, arrow " の入力直後は動作名のみ")
    Expect(!candidates.Update(arrow, 100, 100, 849) && !candidates.visible, arrow " の停止直前は一覧なし")
    Expect(candidates.Update(arrow, 103, 100, 850) && candidates.visible, arrow " の停止250msで候補を表示、微動は許容")
    Expect(!candidates.Update(arrow, 101, 100, 900), "停止中は再描画しない")
    Expect(candidates.Update(arrow, 105, 100, 910) && !candidates.visible, "動き出したら自動表示を閉じる")
    Expect(!candidates.Update(arrow, 115, 100, 1200) && !candidates.visible, "同方向への移動中は候補を出さない")
    candidates.Toggle()
    Expect(!candidates.Update(arrow, 150, 100, 1220) && candidates.visible, "F1 で移動中も一覧を表示")
    candidates.Toggle()
    Expect(!candidates.Update(arrow, 150, 100, 1600) && !candidates.visible, "F1 で閉じたら自動で開き直さない")
    Expect(candidates.Update(arrow "←", 80, 100, 1700) && !candidates.manual && !candidates.visible, "方向転換で停止待ちをやり直す")
}
candidates := GestureCandidates(0)
candidates.Update("→", 80, 0, 0)
Expect(!candidates.Update("→", 80, 0, 1000) && !candidates.visible, "0ms 指定は自動表示を無効化")
rightPath := GesturePath(0, 0, "RB")
rightPath.Move(60, 0)
rightList := rightPath.Hint(defaults, true)
Expect(InStr(rightList, "→←↓  行をコピー") && InStr(rightList, "→↓  Shift+Enter") && !InStr(rightList, "↑↑"), "右から始まる続きだけを列挙")
Expect(InStr(rightPath.Hint(remoteRb, true), "→↓  改行") && !InStr(rightPath.Hint(remoteRb, true), "Shift+Enter"), "Mac の候補を Windows と分離")
Expect(InStr(rightPath.Hint(GestureBook.Resolve("RB", {exe: "", cls: "XLMAIN"}), true), "→↓  セル内で改行"), "候補にもアプリ別の上書きを反映")
hintPanel := GestureHint.Build(stroke.Hint(defaults))
GestureHint.Move(hintPanel.Hwnd, 123, 234, false)
hintPanel.GetPos(&hintX, &hintY)
Expect(hintX = 123 && hintY = 234 && (WinGetExStyle(hintPanel.Hwnd) & 0x20), "入力透過のナビを非表示のまま移動")
Expect(GestureHint.Fit(-10, 200, -1920, 0) <= -200 && GestureHint.Fit(1079, 180, 0, 1080) <= 900, "左側のモニターや画面下端で一覧がはみ出さない")
Expect(!DllCall("IsWindowVisible", "Ptr", hintPanel.Hwnd), "ナビを非表示で構築できる")
hintPanel.Destroy()
stroke.Move(-100, -460)
stroke.Move(-100, -499)
Expect(stroke.path = "↑", "縦499px では同じ方向を追加しない")
stroke.Move(-100, -500)
stroke.Move(-60, -500)
Expect(stroke.path = "↑↑→", "同一方向の繰り返しと方向転換")
stroke.Move(-60, -460)
Expect(!stroke.cancelled && stroke.path = "↑↑→↓" && !defaults.Has(stroke.path), "未登録の4方向入力")
stroke.Move(-100, -460)
Expect(stroke.cancelled, "5ストローク目はキャンセル")
stroke := GesturePath(0, 0)
stroke.Move(-85, 0)
Expect(stroke.path = "←", "高速移動も1回の検出では1方向")
stroke.Move(-760, 0)
stroke.Move(-799, 0)
Expect(stroke.path = "←", "横799px までは1方向")
stroke.Move(-800, 0)
stroke.Move(-2000, 0)
Expect(stroke.path = "←←", "横800px で2つ目、同方向の3つ目は付けない")
stroke.Move(-2000, -40)
stroke.Move(-2000, -500)
Expect(stroke.path = "←←↑↑", "方向転換で長距離の基点を更新する")
stroke := GesturePath(0, 0)
stroke.Move(30, 30)
Expect(stroke.path = "↓", "直線距離で判定し、45度は縦優先")
stroke.Move(0, 0)
Expect(stroke.path = "↓", "押下位置の半径12px未満は無視する")
stroke.Move(0, -12)
Expect(stroke.path = "↓↑", "押下位置から12pxで判定を再開する")
stroke := GesturePath(0, 0)
stroke.Move(60, 0)
stroke.Move(159, 0)
stroke.Move(159, 40)
Expect(stroke.path = "→↓", "同方向の移動でも折り返しの基点を更新する")
G("RB", "←", "プロファイル別", "^b")
Expect(GestureBook.Resolve("RB", plain)["←"].action = "^b" && GestureBook.Resolve("RB", {exe: "Claude.exe"})["←"].action = "^!{Left}", "共通、プロファイル、アプリの順に上書き")
GApp({title: "Test title"})
for key in ["F2", "F17", "MB", "X1B"]
    G(key, "←", "テスト", "^c")
G("RB", "WheelUp", "ホイール", "^c")
Expect(GestureBook.Resolve("RB", plain).Has("WheelUp") && GestureBook.Resolve("F17", plain).Has("←"), "ホイールとキーの追加登録")
GestureInput.active := GestureInput.NewSession("RB", 0, GestureBook.Resolve("RB", plain), 0, 0)
GestureInput.active.key := "RButton"
Expect(GestureInput.IsHeld("RButton") && !GestureInput.IsHeld("XButton2"), "入力を開始したボタンだけを捕捉する")
Expect(GestureInput.CanCombine("LB") && GestureInput.CanCombine("WheelUp") && !GestureInput.CanCombine("WheelDown"), "登録された複合操作だけを捕捉する")
GestureInput.active.leftHeld := true
Expect(!GestureInput.CanCombine("LB"), "左ボタンの解放までは複合操作を重ねない")
GestureInput.Cancel()
GestureInput.Finish("LButton")
Expect(!GestureInput.active.leftHeld && GestureInput.IsHeld("RButton"), "取り消し後の左ボタン解放で右ボタンの監視を保つ")
Expect(GestureInput.active.track.cancelled && !GestureInput.CanCombine("LB"), "Esc 後はクリックも複合操作も実行しない")
GestureInput.Reset()
Expect(!GestureInput.active, "一時停止で入力状態を破棄する")

; --- 通常権限での起動 ----------------------------------------------------------
marker := temp "\shellrun.txt"
shellRunOk := false
try {
    ShellRun(A_ComSpec, '/c echo ok > "' marker '"', "", "", 0)
    Loop 30 {
        if FileExist(marker) {
            shellRunOk := true
            break
        }
        Sleep 100
    }
}
Expect(shellRunOk, "エクスプローラー経由でプログラムを起動できる")

try DirDelete(temp, true)
FileAppend(failures = 0 ? "selftest: すべて成功`n" : "selftest: 失敗 " failures " 件`n", "*", "UTF-8")
ExitApp(failures = 0 ? 0 : 1)
