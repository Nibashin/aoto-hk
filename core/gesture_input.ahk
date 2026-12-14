class GestureInput {
    static active := 0
    static ready := false
    static timer := 0

    static Init(smoke := false) {
        GestureBook.Load()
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
        for extra in ["LB", "WheelUp", "WheelDown"] {
            HotIf(ObjBindMethod(this, "CanCombine", extra))
            Hotkey("*" (extra = "LB" ? "LButton" : extra), ObjBindMethod(this, "Combine", extra))
        }
        HotIf()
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
            for pattern in Context.patterns
                if WinExist(pattern " ahk_id " hwnd)
                    return false
            entries := GestureBook.Resolve(start, target)
            if !entries.Count
                return false
            this.pending := this.NewSession(base, hwnd, entries, x, y)
            return true
        }
        return false
    }

    static NewSession(trigger, hwnd, entries, x, y) {
        return {trigger: trigger, hwnd: hwnd, entries: entries, track: GesturePath(x, y)}
    }

    static Begin(base, key, *) {
        Critical()
        if this.active
            return
        session := this.pending
        session.key := key
        this.active := session
        SetTimer(this.timer, 10)
        try {
            if !WinActive(session.hwnd)
                WinActivate(session.hwnd)
        }
    }

    static Poll() {
        Critical()
        session := this.active
        if !session || session.track.cancelled
            return
        if Context.IsPassthrough() {
            this.Cancel()
            return
        }
        MouseGetPos(&x, &y)
        old := session.track.path
        session.track.Move(x, y)
        if old != session.track.path || session.track.cancelled
            ToolTip(session.track.Hint(session.entries),,, 12)
    }

    static Cancel(*) {
        if this.active
            this.active.track.cancelled := true
        ToolTip(,,, 12)
    }

    static Reset() {
        if this.timer
            SetTimer(this.timer, 0)
        this.active := 0
        ToolTip(,,, 12)
    }

    static CanCombine(extra, *) {
        session := this.active
        return session && session.trigger = "RB" && !session.track.cancelled
            && session.track.path = "" && session.entries.Has(extra)
    }

    static Combine(extra, *) {
        Critical()
        this.Poll()
        if !this.CanCombine(extra)
            return
        session := this.active
        this.Cancel()
        this.Execute(session, extra)
    }

    static Finish(key, *) {
        Critical()
        session := this.active
        if !session || session.key != key
            return
        this.Poll()
        this.Reset()
        if session.track.cancelled
            return
        if session.track.path = "" {
            MouseGetPos(,, &under)
            if under = session.hwnd
                Send("{Blind}{" key "}")
        } else
            this.Execute(session, session.track.path)
    }

    static Execute(session, path) {
        if !session.entries.Has(path) || !WinActive(session.hwnd) || Context.IsPassthrough()
            return
        action := session.entries[path].action
        Critical("Off")
        try {
            if IsObject(action)
                action.Call(session.hwnd)
            else
                Send(action)
        } catch as err {
            TrayTip(err.Message, "ジェスチャーを実行できません")
        }
    }
}

class GestureActions {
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
