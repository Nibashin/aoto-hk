; Chrome の専用ウィンドウを一つだけ登録する。閉じた HWND が再利用されても
; 誤って有効にならないよう、ウィンドウと共に消えるプロパティを照合する。
class RemoteMac {
    static hwnd := 0
    static title := ""
    static tag := "aoto-hk.RemoteMac." A_ScriptHwnd
    static pauseMs := 570
    static paused := false
    static held := false

    static Active(target := 0) {
        h := this.hwnd
        if !h || (target && target != h) || !WinActive(h)
            return false
        return this.Registered(h)
    }

    static Registered(h) {
        if !h || h != this.hwnd
            return false
        try return DllCall("GetProp", "Ptr", h, "Str", this.tag, "Ptr") = A_ScriptHwnd
            && this.WindowTitle(h) == this.title
        return false
    }

    static WindowTitle(h) {
        buf := Buffer(8192, 0)
        n := DllCall("GetWindowTextW", "Ptr", h, "Ptr", buf, "Int", 4096)
        return n && n < 4095 ? StrGet(buf, n, "UTF-16") : ""
    }

    static Clear() {
        MacPointer.Stop()
        this.Resume()
        if this.hwnd
            DllCall("RemoveProp", "Ptr", this.hwnd, "Str", this.tag, "Ptr")
        this.hwnd := 0
        this.title := ""
    }

    static Register(h) {
        title := this.WindowTitle(h)
        this.Clear()
        if title = "" || !DllCall("SetProp", "Ptr", h, "Str", this.tag, "Ptr", A_ScriptHwnd)
            return false
        this.hwnd := h
        this.title := title
        return true
    }

    static Toggle(first, second, *) {
        h := WinActive("ahk_exe chrome.exe ahk_class Chrome_WidgetWin_1")
        if !h || this.held
            return
        this.held := true
        try {
            if this.Active(h) {
                this.Clear()
                status := "Mac OFF"
            } else if this.Register(h) {
                IME.Set(0, h)
                status := "Mac ON"
            } else
                status := "Mac 登録失敗"
            ToolTip(status,,, 19)
            SetTimer(() => ToolTip(,,, 19), -1300)
            KeyWait(first)
            KeyWait(second)
        } finally {
            this.held := false
        }
    }

    ; Chrome 側で左 Ctrl だけを Command に変換。右 Ctrl は Control のまま。
    static Sequence(keys) {
        static names := Map("<^", "LCtrl", ">^", "RCtrl", "!", "LAlt", "+", "LShift")
        down := up := ""
        while RegExMatch(keys, "^(<\^|>\^|!|\+)", &m) {
            key := names[m[0]]
            down .= "{" key " down}"
            up := "{" key " up}" up
            keys := SubStr(keys, m.Len + 1)
        }
        return down keys up
    }

    static ScreenAction(keys) {
        static actions := Map(">^+6",1, ">^+7",1, ">^+8",1, ">^+9",1, "{F11}",1,
            ">^<^f",1, "<^{Tab}",1, "<^+{Tab}",1, "<^{sc01A}",1)
        return actions.Has(keys)
    }

    static Dispatch(keys, target := 0) {
        if !keys || !this.Active(target)
            return false
        if keys = ">^{Space}" {
            SetKeyDelay(20, 25)
            SendEvent(this.Sequence(keys))
        } else
            SendInput(this.Sequence(keys))
        if this.ScreenAction(keys) && this.Active(target)
            this.PausePointer()
        return true
    }

    static PausePointer() {
        this.paused := true
        SetTimer(RemoteMac.ReleaseTimer, -this.pauseMs)
        SetTimer(RemoteMac.FocusTimer, 30)
        BlockInput("MouseMove")
    }

    static ReleaseTimer := (*) => RemoteMac.Resume()
    static FocusTimer := (*) => RemoteMac.CheckFocus()
    static CheckFocus() {
        if !RemoteMac.Active()
            RemoteMac.Resume()
    }

    static Resume() {
        if !this.paused
            return
        BlockInput("MouseMoveOff")
        this.paused := false
        SetTimer(RemoteMac.ReleaseTimer, 0)
        SetTimer(RemoteMac.FocusTimer, 0)
    }

    static EditKey(key, shift, mods := "") {
        static arrows := Map("h","Left", "j","Down", "k","Up", "l","Right")
        static moves := Map("w","!{Right}", "b","!{Left}", "0","<^{Left}", "4","<^{Right}", "o","{Enter}")
        static commands := Map("u","<^z", "r","<^+z", "c","<^c", "p","<^v", "t","<^t", "f",">^{Space}", "m",">^+9")
        if arrows.Has(key)
            return mods "{" arrows[key] "}"
        if moves.Has(key)
            return (shift ? "+" : "") moves[key]
        if key = "g"
            return shift ? "<^{Down}" : "<^{Up}"
        if key = "x"
            return shift ? "{Delete}" : "{BS}"
        return commands[key]
    }

    static Edit(key, *) {
        Keyboard.henkanUsed := true
        mods := ""
        for name, prefix in Map("LCtrl","<^", "RCtrl",">^", "Shift","+", "Alt","!")
            if GetKeyState(name, "P")
                mods .= prefix
        this.Dispatch(this.EditKey(key, GetKeyState("Shift", "P"), mods))
        if key = "f" || key = "m"
            KeyWait(key)
    }
}

; 任意の位置確認用リング。既定では非表示。クリック先の中央はくり抜く。
class MacPointer {
    static panel := 0
    static tick := (*) => MacPointer.Update()

    static Build() {
        panel := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x08000020")
        panel.BackColor := "00E5FF"
        panel.Show("Hide w29 h29")
        outer := DllCall("gdi32\CreateEllipticRgn", "Int",0, "Int",0, "Int",29, "Int",29, "Ptr")
        inner := DllCall("gdi32\CreateEllipticRgn", "Int",3, "Int",3, "Int",26, "Int",26, "Ptr")
        shape := DllCall("gdi32\CombineRgn", "Ptr",outer, "Ptr",outer, "Ptr",inner, "Int",4)
        DllCall("gdi32\DeleteObject", "Ptr",inner)
        if !shape || !DllCall("SetWindowRgn", "Ptr",panel.Hwnd, "Ptr",outer, "Int",1) {
            DllCall("gdi32\DeleteObject", "Ptr",outer)
            panel.Destroy()
            throw Error("リングを描画できません")
        }
        WinSetTransparent(230, panel.Hwnd)
        return panel
    }

    static Toggle(*) {
        if this.panel
            this.Stop()
        else {
            this.panel := this.Build()
            SetTimer(this.tick, 15)
        }
        KeyWait("F8")
    }

    static Update() {
        if !this.panel
            return
        CoordMode("Mouse", "Screen")
        MouseGetPos(&x, &y, &under)
        if A_IsSuspended || !RemoteMac.Active() || under != RemoteMac.hwnd {
            this.panel.Hide()
            return
        }
        DllCall("SetWindowPos", "Ptr",this.panel.Hwnd, "Ptr",-1, "Int",x-14, "Int",y-14,
            "Int",0, "Int",0, "UInt",0x51)
    }

    static Stop(*) {
        if this.panel {
            SetTimer(this.tick, 0)
            this.panel.Destroy()
            this.panel := 0
        }
    }
}
