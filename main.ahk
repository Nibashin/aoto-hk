#Requires AutoHotkey v2.0
; 二重起動の処理は App.ClosePreviousInstances で自前で行う。
; UI アクセス版で動いている前のインスタンスは、通常版からは終了させられないため。
#SingleInstance Off

; ==============================================================================
; aoto-hk の唯一の起動点。仕様は docs\spec.md を参照。
; ==============================================================================

SetWorkingDir A_ScriptDir
SetTitleMatchMode 2    ; ウィンドウタイトルは部分一致
InstallKeybdHook       ; 修飾キーの物理状態を正しく読むために必要

#Include core\config.ahk
#Include core\context.ahk
#Include core\remote_mac.ahk
#Include core\ime.ahk
#Include core\shellrun.ahk
#Include core\legacy.ahk
#Include core\gestures.ahk
#Include core\gesture_input.ahk
#Include core\tray.ahk
#Include keyboard\keys.ahk

App.Start()

; 非常停止。一時停止中でも、対象外ウィンドウの上でも効く。
#SuspendExempt
^!F12:: App.ToggleSuspend()
#SuspendExempt False

class App {
    static IsUiAccess => InStr(A_AhkPath, "_UIA.exe") > 0
    static LogPath => A_ScriptDir "\local\aoto-hk.log"

    static Start() {
        if A_Args.Length > 0 && A_Args[1] = "/smoke" {
            this.Smoke()
            return
        }
        Config.Load()
        if this.RelaunchWithUiAccess()
            ExitApp
        if !this.ClosePreviousInstances()
            ExitApp
        Context.Load()
        if Config.Enabled("keyboard")
            Keyboard.Init()
        if Config.Enabled("gestures") {
            Legacy.Stop()
            if Legacy.Hwnd()
                this.Warn("MouseGestureL を停止できないためジェスチャーを切り替えませんでした。")
            else
                GestureInput.Init()
        } else
            Legacy.Start()
        Tray.Build()
        OnExit(ObjBindMethod(this, "HandleExit"))
        this.Log("起動 プロファイル=" Config.profile " UIアクセス=" (this.IsUiAccess ? "あり" : "なし"))
    }

    ; 起動時エラーの確認用（main.ahk /smoke）。
    ; 起動処理を通しで実行し、すぐ終了する。結果は標準出力、失敗なら終了コード 1。
    ; 動いている aoto-hk は止めず、MouseGestureL も起動しない。
    static Smoke() {
        A_IconHidden := true
        try {
            Config.Load()
            Context.Load()
            if Config.Enabled("keyboard")
                Keyboard.Init()
            Tray.Build()
            Legacy.Hwnd()
            Legacy.FindV1()
            if Config.Enabled("gestures")
                GestureInput.Init(true)
            FileAppend("smoke: ok プロファイル=" Config.profile "`n", "*", "UTF-8")
            ExitApp(0)
        } catch as e {
            FileAppend("smoke: 失敗 " e.Message " (" e.File " " e.Line " 行目)`n", "*", "UTF-8")
            ExitApp(1)
        }
    }

    ; プロファイルが UI アクセスを求めていて、今が通常版なら、UI アクセス版で起動し直す。
    ; 起動し直したら true を返す。
    static RelaunchWithUiAccess() {
        if Config.Get("startup", "ui_access", "0") != "1" || this.IsUiAccess
            return false
        uiaExe := A_ProgramFiles "\AutoHotkey\v2\AutoHotkey64_UIA.exe"
        if !FileExist(uiaExe) {
            this.Log("UI アクセス版が見つからないため通常版で動作: " uiaExe)
            return false
        }
        try {
            Run('"' uiaExe '" "' A_ScriptFullPath '"')
            return true
        } catch as e {
            this.Log("UI アクセス版の起動に失敗したため通常版で動作: " e.Message)
            return false
        }
    }

    ; 先に動いているインスタンスを終了させる。終了させられなければ false を返す。
    static ClosePreviousInstances() {
        ownPid := ProcessExist()
        DetectHiddenWindows true
        windows := WinGetList(A_ScriptFullPath " ahk_class AutoHotkey")
        ok := true
        for hwnd in windows {
            pid := 0
            try pid := WinGetPID(hwnd)
            if !pid || pid = ownPid
                continue
            try PostMessage(0x10, 0, 0, , hwnd)    ; WM_CLOSE
            if ProcessWaitClose(pid, 3) {
                try ProcessClose(pid)
                if ProcessWaitClose(pid, 2)
                    ok := false
            }
        }
        DetectHiddenWindows false
        if !ok {
            this.Log("前のインスタンスを終了できなかったため起動を中止")
            MsgBox("先に動いている aoto-hk を終了できませんでした。`nトレイアイコンから「終了」を選んでから、もう一度起動してください。", "aoto-hk", "Icon!")
        }
        return ok
    }

    static ToggleSuspend() {
        GestureInput.Reset()
        RemoteMac.Resume()
        Suspend(-1)
        suspended := A_IsSuspended
        Legacy.SetSuspend(suspended)
        Keyboard.SetWatchdog(!suspended)
        Tray.ShowSuspended(suspended)
        ToolTip(suspended ? "aoto-hk: 一時停止中（Ctrl+Alt+F12 で再開）" : "aoto-hk: 再開しました")
        SetTimer(() => ToolTip(), -1500)
    }

    static SwitchProfile(name, *) {
        if name = Config.profile
            return
        Config.SetActiveProfile(name)
        this.Log("プロファイル切替 " Config.profile " → " name)
        Reload()
    }

    ; GitHub から取り込む。検証に通って取り込めたときだけ再読込する。
    static Update(*) {
        code := RunWait(this.PowerShellCommand("update.ps1"))
        if code = 0
            Reload()
    }

    static Doctor(*) {
        Run(this.PowerShellCommand("doctor.ps1", "-Pause"))
    }

    static PowerShellCommand(script, args := "") {
        return 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' A_ScriptDir '\setup\' script '" ' args
    }

    static HandleExit(reason, code) {
        RemoteMac.Clear()
        ; 再読込や入れ替えのときは従来のジェスチャーを止めない。明示的な終了のときだけ止める。
        if reason = "Menu" || reason = "Exit"
            Legacy.Stop()
    }

    static Log(message) {
        try {
            DirCreate(A_ScriptDir "\local")
            FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") " " message "`n", this.LogPath, "UTF-8")
        }
    }

    static Warn(message) {
        this.Log("警告: " message)
        TrayTip(message, "aoto-hk", "Icon!")
    }
}
