; 同じフォルダの本体だけを探す。診断・切り替え用のプロセスは別のタイトルを使う。
class AppInstance {
    static Others(prefix := A_ScriptFullPath " - AutoHotkey") {
        hidden := A_DetectHiddenWindows
        mode := A_TitleMatchMode
        try {
            DetectHiddenWindows true
            SetTitleMatchMode 1
            windows := []
            for hwnd in WinGetList(prefix " ahk_class AutoHotkey") {
                if hwnd != A_ScriptHwnd
                    windows.Push(hwnd)
            }
            return windows
        } finally {
            SetTitleMatchMode mode
            DetectHiddenWindows hidden
        }
    }

    static Toggle() {
        ; 長押しによる再実行は、先に切り替えているプロセスがいる間は無視する。
        title := "aoto-hk /toggle " A_ScriptFullPath
        if this.Others(title).Length
            return
        WinSetTitle(title, A_ScriptHwnd)
        started := this.Switch(A_ScriptFullPath)
        ToolTip(started ? "aoto-hk を起動します" : "aoto-hk を終了しました")
        KeyWait("F11")
        WinSetTitle("aoto-hk helper", A_ScriptHwnd)  ; 表示中でも次の押下を受け付ける
        Sleep 800
    }

    static Switch(scriptPath) {
        windows := this.Others(scriptPath " - AutoHotkey")
        if !windows.Length {
            ; 再読込時に /toggle が再実行されないよう、本体は引数なしで起動する。
            Run('"' A_AhkPath '" "' scriptPath '"')
            return true
        }
        hidden := A_DetectHiddenWindows
        try {
            DetectHiddenWindows true
            for hwnd in windows {
                ; WM_COMMAND / ID_TRAY_EXIT。通常の終了処理で MouseGestureL も止める。
                PostMessage(0x111, 65307, 0, , hwnd)
                if !WinWaitClose(hwnd,, 5)
                    throw Error("終了を確認できませんでした。")
            }
        } finally {
            DetectHiddenWindows hidden
        }
        return false
    }
}
