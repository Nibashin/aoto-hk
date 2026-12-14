; ==============================================================================
; 従来の MouseGestureL（AutoHotkey v1）の起動・停止。
; 第 2 段階で自作のジェスチャーエンジンに置き換えたら、このファイルは削除する。
; ==============================================================================

class Legacy {
    static ScriptPath => A_ScriptDir "\MouseGestureL\MouseGestureL.ahk"

    static Start() {
        if !Config.Enabled("legacy_mousegesturel") || this.Hwnd()
            return
        exe := this.FindV1()
        if exe = "" {
            App.Warn("AutoHotkey v1 が見つからないため、MouseGestureL を起動できません。")
            return
        }
        if !FileExist(this.ScriptPath) {
            App.Warn("MouseGestureL が見つかりません: " this.ScriptPath)
            return
        }
        try {
            ; これまでと同じ通常の権限で動かす。
            if App.IsUiAccess
                ShellRun(exe, '"' this.ScriptPath '"', A_ScriptDir "\MouseGestureL")
            else
                Run('"' exe '" "' this.ScriptPath '"', A_ScriptDir "\MouseGestureL")
        } catch as e {
            App.Warn("MouseGestureL の起動に失敗しました: " e.Message)
        }
    }

    static Stop() {
        if !Config.Enabled("legacy_mousegesturel") && !Config.Enabled("gestures")
            return
        DetectHiddenWindows true
        try {
            if hwnd := WinExist(this.ScriptPath " ahk_class AutoHotkey") {
                PostMessage(0x10, 0, 0, , hwnd)    ; WM_CLOSE
                WinWaitClose(hwnd,, 3)
            }
        }
        DetectHiddenWindows false
    }

    ; 一時停止の状態を合わせる。MouseGestureL 側は「切り替え」しかできないので、今の状態を見てから送る。
    static SetSuspend(suspended) {
        if !Config.Enabled("legacy_mousegesturel")
            return
        DetectHiddenWindows true
        try {
            if hwnd := WinExist(this.ScriptPath " ahk_class AutoHotkey") {
                fileMenu := DllCall("GetSubMenu", "Ptr", DllCall("GetMenu", "Ptr", hwnd, "Ptr"), "Int", 0, "Ptr")
                state := DllCall("GetMenuState", "Ptr", fileMenu, "UInt", 65404, "UInt", 0, "UInt")    ; ID_FILE_SUSPEND
                isSuspended := (state != 0xFFFFFFFF) && (state & 0x8) != 0
                if isSuspended != !!suspended
                    PostMessage(0x111, 65305, 0, , hwnd)    ; WM_COMMAND / ID_TRAY_SUSPEND
            }
        }
        DetectHiddenWindows false
    }

    static Hwnd() {
        DetectHiddenWindows true
        hwnd := WinExist(this.ScriptPath " ahk_class AutoHotkey")
        DetectHiddenWindows false
        return hwnd
    }

    ; AutoHotkey v1 の実行ファイルを探す。設定の [legacy] ahk_v1 が優先。
    static FindV1() {
        configured := Config.Get("legacy", "ahk_v1")
        if configured != "" && FileExist(configured)
            return configured
        Loop Files, A_ProgramFiles "\AutoHotkey\v1*", "D" {
            candidate := A_LoopFileFullPath "\AutoHotkeyU64.exe"
            if FileExist(candidate)
                return candidate
        }
        return ""
    }
}
