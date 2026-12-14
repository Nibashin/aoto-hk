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
#Include ..\core\legacy.ahk
#Include ..\core\context.ahk
#Include ..\core\ime.ahk
#Include ..\core\shellrun.ahk
#Include ..\keyboard\keys.ahk

; Legacy が参照する本体の代役。テストでは実際の起動処理を呼ばない。
class App {
    static IsUiAccess := false
    static Warn(message) {
        Expect(false, message)
    }
}

failures := 0

Expect(condition, name) {
    global failures
    if !condition
        failures += 1
    FileAppend((condition ? "ok   " : "FAIL ") name "`n", "*", "UTF-8")
}

; --- 設定の読み込み: 一時フォルダに設定一式を作って確かめる --------------------
temp := A_Temp "\aoto-hk-selftest-" A_TickCount
DirCreate(temp "\profiles")
DirCreate(temp "\local")
FileAppend("; コメント`n[modules]`nkeyboard=1`nlegacy_mousegesturel=0`n`n[passthrough]`nremote=Chrome リモート デスクトップ`ngame=ahk_class Foo`n", temp "\profiles\_common.ini", "UTF-8-RAW")
FileAppend("[modules]`nlegacy_mousegesturel=1`n[passthrough]`ngame=`n", temp "\profiles\alpha.ini", "UTF-8-RAW")
FileAppend("[modules]`nkeyboard=0`n", temp "\profiles\beta.ini", "UTF-8-RAW")
FileAppend("[extra]`nKey With Space = 値 = そのまま `n", temp "\local\local.ini", "UTF-8-RAW")

Config.root := temp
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
