#Include copy_probe.ahk
#Include gesture_hint.ahk

class GestureInput {
    static active := 0
    static ready := false
    static timer := 0
    static candidateDelay := 250

    static Init(smoke := false) {
        GestureBook.Load()
        delay := Config.Get("gestures", "candidate_delay_ms", "250")
        this.candidateDelay := IsInteger(delay) && delay >= 0 ? Integer(delay) : 250
        this.timer := ObjBindMethod(this, "Poll")
        CoordMode("Mouse", "Screen")
        for base, key in GestureBook.keys {
            HotIf(ObjBindMethod(this, "CanBegin", base))
            Hotkey("$*" key, ObjBindMethod(this, "Begin", base, key))
            HotIf(ObjBindMethod(this, "IsHeld", key))
            Hotkey("$*" key " Up", ObjBindMethod(this, "Finish", key))
        }
        HotIf((*) => !!this.active)
        Hotkey("*Esc", ObjBindMethod(this, "Cancel"))
        Hotkey("*F1", ObjBindMethod(this, "ToggleList"))
        HotIf((*) => this.active && this.active.leftHeld)
        Hotkey("*LButton Up", ObjBindMethod(this, "Finish", "LButton"))
        for extra in ["LB", "WheelUp", "WheelDown"] {
            HotIf(ObjBindMethod(this, "CanCombine", extra))
            Hotkey("*" (extra = "LB" ? "LButton" : extra), ObjBindMethod(this, "Combine", extra))
        }
        HotIf()
        if !smoke
            CopyProbe.Start()
        this.ready := !smoke
    }

    static IsHeld(key, *) {
        return this.active && this.active.key = key
    }

    static Origin(base, ctrl, shift, alt, win) {
        if base = "RB" && alt
            return ""
        return (ctrl ? "Ctrl+" : "") (shift ? "Shift+" : "") (alt ? "Alt+" : "") (win ? "Win+" : "") base
    }

    static CanBegin(base, *) {
        if !this.ready || A_IsSuspended
            return false
        if this.active
            return this.active.trigger = base
        if Context.IsPassthrough()
            return false
        start := this.Origin(base, GetKeyState("Ctrl", "P"), GetKeyState("Shift", "P"),
            GetKeyState("Alt", "P"), GetKeyState("LWin", "P") || GetKeyState("RWin", "P"))
        if !start
            return false
        MouseGetPos(&x, &y, &hwnd)
        if !hwnd
            return false
        try {
            target := {exe: WinGetProcessName(hwnd), cls: WinGetClass(hwnd), title: WinGetTitle(hwnd)}
            if target.cls = "ZBrush" || target.cls = "Qt6101QWindowIcon" || InStr(target.cls, "__video_control_biz__")
                return false
            ; タスクバーやメニューなど、前面にできないウィンドウのクリックを奪わない。
            if target.cls ~= "^(Shell_TrayWnd|Shell_SecondaryTrayWnd|#32768|tooltips_class32)$" || (WinGetExStyle(hwnd) & 0x08000000)
                return false
            remote := RemoteMac.Active(hwnd)
            if !remote {
                for pattern in Context.patterns
                    if WinExist(pattern " ahk_id " hwnd)
                        return false
            }
            entries := GestureBook.Resolve(start, target, remote)
            if !entries.Count
                return false
            this.pending := this.NewSession(base, hwnd, entries, x, y, remote, start)
            return true
        }
        return false
    }

    static NewSession(trigger, hwnd, entries, x, y, remote := false, start := "") {
        return {remote: remote, trigger: trigger, hwnd: hwnd, entries: entries,
            track: GesturePath(x, y, start != "" ? start : trigger), leftHeld: false,
            candidates: GestureCandidates(this.candidateDelay)}
    }

    static Begin(base, key, *) {
        Critical()
        if this.active
            return
        session := this.pending
        session.key := key
        session.checkCopy := !session.remote && base = "RB" && Config.Get("diagnostics", "rb_copy") = "1"
        if session.checkCopy {
            session.wasActive := !!WinActive(session.hwnd)
            session.selStart := session.wasActive ? CopyProbe.Selection(session.hwnd) : "unknown"
        }
        this.active := session
        try {
            if !WinActive(session.hwnd)
                WinActivate(session.hwnd)
        }
        SetTimer(this.timer, GesturePath.interval)
        this.Poll()
    }

    static Poll(refresh := true) {
        Critical()
        session := this.active
        if !session || session.track.cancelled
            return
        if Context.IsPassthrough() {
            this.Cancel()
            return
        }
        MouseGetPos(&x, &y)
        session.track.Move(x, y)
        if session.HasOwnProp("checkCopy") && session.checkCopy
            && CopyProbe.Downward(x - session.track.startX, y - session.track.startY)
            session.sawDown := true
        if refresh && (session.track.cancelled || session.candidates.Update(session.track.path, x, y, A_TickCount))
            this.RefreshHint()
    }

    static ToggleList(*) {
        Critical()
        if this.active {
            this.active.candidates.Toggle()
            this.RefreshHint()
        }
    }

    static RefreshHint() {
        session := this.active
        if !session || session.track.cancelled || (session.track.path = "" && !session.candidates.visible && !session.leftHeld) {
            GestureHint.Hide()
            return
        }
        message := session.leftHeld && session.track.path = "" ? "RB + LB : " session.entries["LB"].label
            : session.track.Hint(session.entries, session.candidates.visible)
        GestureHint.Show(message)
    }

    static Cancel(*) {
        if this.active
            this.active.track.cancelled := true
        GestureHint.Hide()
    }

    static Reset() {
        if this.timer
            SetTimer(this.timer, 0)
        this.active := 0
        GestureHint.Hide()
    }

    static CanCombine(extra, *) {
        session := this.active
        return session && session.trigger = "RB" && !session.track.cancelled && !session.leftHeld
            && session.track.path = "" && session.entries.Has(extra)
    }

    static Combine(extra, *) {
        Critical()
        this.Poll()
        if !this.CanCombine(extra)
            return
        session := this.active
        if extra = "LB" {
            session.leftHeld := true
            this.RefreshHint()
            return
        }
        this.Cancel()
        this.Execute(session, extra)
    }

    static Finish(key, *) {
        Critical()
        session := this.active
        if !session || (session.key != key && !(key = "LButton" && session.leftHeld))
            return
        this.Poll(false)  ; 解放時の最終判定では、すぐに消すナビを描画しない。
        if session.leftHeld {
            ; 最初に離した時点で確定。移動や Esc で取り消したら閉じない。
            closeWindow := !session.track.cancelled && session.track.path = ""
            session.leftHeld := false
            this.Cancel()
            if key = session.key
                this.Reset()
            if closeWindow
                this.Execute(session, "LB")
            return
        }
        this.Reset()
        if session.HasOwnProp("sawDown") && (session.track.cancelled || session.track.path != "↓")
            CopyProbe.Skip(session, session.track.cancelled ? "cancelled" : "different-path")
        if session.track.cancelled
            return
        if session.track.path = "" {
            MouseGetPos(&x, &y, &under)
            if under != session.hwnd
                return
            track := session.track
            if GestureBook.buttons.Has(session.trigger) && (x != track.startX || y != track.startY) {
                ; しきい値未満の短いドラッグも、押した位置と離した位置を保つ。
                MouseMove(track.startX, track.startY, 0)
                Send("{Blind}{" key " Down}")
                try {
                    MouseMove(x, y, 0)
                    Sleep(1)
                } finally {
                    Send("{Blind}{" key " Up}")
                }
            } else
                Send("{Blind}{" key "}")
        } else
            this.Execute(session, session.track.path)
    }

    static Execute(session, path) {
        probe := path = "↓" && session.HasOwnProp("checkCopy") && session.checkCopy
        if !session.entries.Has(path) || !WinActive(session.hwnd) || Context.IsPassthrough()
            || session.remote != RemoteMac.Active(session.hwnd) {
            if probe
                CopyProbe.Skip(session, session.entries.Has(path) ? "focus-or-mode" : "unmapped")
            return
        }
        action := session.entries[path].action
        Critical("Off")
        try {
            if probe && (action = "^c" || action = "^{Insert}") {
                CopyProbe.SendCopy(session, action)
                return
            }
            if probe
                CopyProbe.Skip(session, "other-action")
            if IsObject(action)
                action.Call(session.hwnd)
            else {
                if action = "^v" && !session.remote
                    CopyProbe.Paste()
                GestureActions.SendKeys(session, action)
            }
        } catch as err {
            TrayTip(err.Message, "ジェスチャーを実行できません")
        }
    }
}

class GestureActions {
    static copyPressMs := 25

    static IsLocalCopy(session, keys) {
        return !session.remote && session.track.start = "RB" && session.track.path = "↓" && keys = "^c"
    }

    ; 診断の有無にかかわらず、通常の RB↓ だけ押下時間を確保する。
    static SendKeys(session, keys) {
        if !this.IsLocalCopy(session, keys) {
            Send(keys)
            return
        }
        delay := A_KeyDelay
        duration := A_KeyDuration
        previous := A_IsCritical
        Critical()
        try {
            SetKeyDelay(-1, this.copyPressMs)
            SendEvent("^c")
        } finally {
            SetKeyDelay(delay, duration)
            Critical(previous)
        }
    }

    static history := []
    static last := 0

    ; →← を 1 秒以内に繰り返したときは、最初のウィンドウ順をたどる。
    static Previous(cycle) {
        if !cycle || A_TickCount - this.last > 1000 || !this.history.Length
            this.history := WinGetList()
        this.last := cycle ? A_TickCount : 0
        while this.history.Length {
            hwnd := this.history.RemoveAt(1)
            try {
                if WinActive(hwnd) || WinGetExStyle(hwnd) & 0x80 || !WinGetTitle(hwnd)
                    continue
                if WinGetClass(hwnd) ~= "^(Progman|WorkerW|Shell_TrayWnd)$"
                    continue
                WinActivate(hwnd)
                return
            }
        }
    }

    static StartDontSleep() {
        exe := Config.Get("dontsleep", "exe")
        SplitPath(exe, , &dir, &ext)
        if ext != "exe" || !FileExist(exe) || DirExist(exe)
            throw Error("DontSleep が見つかりません。local\local.ini の [dontsleep] の exe を確認してください。")
        ShellRun(exe, "-bg please_sleep_mode=0 block_standby=1 enable=1", dir)
    }

    ; Windows に通常のスリープを要求する。既に付与されている電源操作の権限を
    ; 呼び出しの間だけ有効にし、復帰時や失敗時には元の状態に戻す。
    static SleepNow() {
        if !DllCall("Advapi32\OpenProcessToken", "Ptr", -1, "UInt", 0x28, "Ptr*", &token := 0)
            throw OSError()
        try {
            request := Buffer(16, 0)
            NumPut("UInt", 1, request)
            if !DllCall("Advapi32\LookupPrivilegeValueW", "Ptr", 0, "Str", "SeShutdownPrivilege", "Ptr", request.Ptr + 4)
                throw OSError()
            NumPut("UInt", 2, request, 12)  ; SE_PRIVILEGE_ENABLED
            previous := Buffer(16, 0)
            ok := DllCall("Advapi32\AdjustTokenPrivileges", "Ptr", token, "Int", false,
                "Ptr", request, "UInt", previous.Size, "Ptr", previous, "UInt*", &size := 0)
            if !ok || A_LastError
                throw OSError()
            try {
                ; 休止・強制・復帰イベント無効化はすべて指定しない。
                if !DllCall("PowrProf\SetSuspendState", "UChar", 0, "UChar", 0, "UChar", 0, "UChar")
                    throw OSError()
            } finally {
                DllCall("Advapi32\AdjustTokenPrivileges", "Ptr", token, "Int", false,
                    "Ptr", previous, "UInt", 0, "Ptr", 0, "Ptr", 0)
            }
        } finally {
            DllCall("CloseHandle", "Ptr", token)
        }
    }

    static QuickAI(region := false) {
        script := EnvGet("USERPROFILE") "\Projects\quickAI\trigger.ahk"
        if !FileExist(script) {
            TrayTip("quickAI が未導入です", "quickAI")
            return
        }
        exe := Legacy.FindV1()
        if !exe {
            TrayTip("trigger.ahk 用の AutoHotkey v1 がありません", "quickAI")
            return
        }
        ShellRun(exe, '"' script '"' (region ? " --region" : ""))
    }
}
