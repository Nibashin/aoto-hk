; 方向を入力してから少し止まったら候補を出す。F1 の指定は経路が変わるまで優先。
class GestureCandidates {
    path := ""
    visible := false
    manual := false

    __New(delay) {
        this.delay := delay
    }

    Toggle() {
        this.manual := true
        this.visible := !this.visible
    }

    ; 表示内容を更新するときだけ true を返す。
    Update(path, x, y, now) {
        changed := path != this.path
        if changed {
            this.path := path
            this.manual := false
        }
        if this.manual || path = ""
            return false
        if changed || (x - this.x)**2 + (y - this.y)**2 > 4**2 {
            this.x := x
            this.y := y
            this.since := now
        }
        wasVisible := this.visible
        this.visible := this.delay > 0 && now - this.since >= this.delay
        return changed || wasVisible != this.visible
    }
}

; ナビの追従とジェスチャーの方向判定は別々に行う。
class GestureHint {
    static panel := 0
    static text := ""
    static tick := ObjBindMethod(GestureHint, "Follow")
    static nextFrame := 0
    static margin := Round(14 * A_ScreenDPI / 96)

    static Build(message) {
        panel := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000020")
        panel.BackColor := "000000"
        panel.MarginX := 6
        panel.MarginY := 3
        panel.SetFont("s11 cFFFFFF", "メイリオ")
        panel.AddText("+0x80", message)
        panel.Show("Hide AutoSize")
        WinSetTransparent(220, panel.Hwnd)
        return panel
    }

    static Show(message) {
        if message = this.text
            return
        if message = "" {
            this.Hide()
            return
        }
        ; 表示中のパネルを残したまま、次の内容とサイズを準備する。
        previous := this.panel
        this.panel := this.Build(message)
        this.text := message
        this.panel.GetPos(,, &w, &h)
        this.width := w
        this.height := h
        this.Place(true)
        if previous {
            previous.Destroy()
        } else {
            ; マウスの移動通知がない環境や、間引いた最後の移動もタイマーで拾う。
            OnMessage(0xFF, this.tick)  ; WM_INPUT
            this.MouseNotifications(true)
            SetTimer(this.tick, 10)
        }
    }

    ; 表示中だけマウスの通知を受け取る。座標は通常の画面座標を使う。
    static MouseNotifications(enable) {
        device := Buffer(8 + A_PtrSize, 0)
        NumPut("UShort", 1, "UShort", 2, "UInt", enable ? 0x100 : 1,
            "Ptr", enable ? A_ScriptHwnd : 0, device)  ; RIDEV_INPUTSINK / RIDEV_REMOVE
        return DllCall("RegisterRawInputDevices", "Ptr", device, "UInt", 1, "UInt", device.Size)
    }

    static Follow(*) {
        Critical()
        if !this.panel
            return
        ; 高ポーリングレートのマウスでも位置の更新は最短5ms間隔。
        static frequency := 0
        if !frequency
            DllCall("QueryPerformanceFrequency", "Int64*", &frequency)
        DllCall("QueryPerformanceCounter", "Int64*", &now := 0)
        if now < this.nextFrame
            return
        this.nextFrame := now + frequency / 200
        this.Place(false)
    }

    static Place(first) {
        MouseGetPos(&x, &y)
        if !first && x = this.lastX && y = this.lastY
            return
        this.lastX := x
        this.lastY := y
        ; 画面端では一覧が切れないよう、カーソルと同じモニターの内側に収める。
        monitor := DllCall("MonitorFromPoint", "Int64", (y << 32) | (x & 0xFFFFFFFF), "UInt", 2, "Ptr")
        static info := Buffer(40, 0)
        NumPut("UInt", info.Size, info)
        if DllCall("GetMonitorInfoW", "Ptr", monitor, "Ptr", info) {
            x := this.Fit(x, this.width, NumGet(info, 4, "Int"), NumGet(info, 12, "Int"))
            y := this.Fit(y, this.height, NumGet(info, 8, "Int"), NumGet(info, 16, "Int"))
        } else {
            x += this.margin
            y += this.margin
        }
        this.Move(this.panel.Hwnd, x, y, first)
    }

    static Fit(pos, size, low, high) {
        if pos + this.margin + size <= high
            return pos + this.margin
        return Max(low, pos - this.margin - size)
    }

    static Move(hwnd, x, y, first) {
        ; WinMove の待ち時間を避ける。サイズ・フォーカス・重なり順を維持する。
        DllCall("SetWindowPos", "Ptr", hwnd, "Ptr", 0, "Int", x, "Int", y,
            "Int", 0, "Int", 0, "UInt", first ? 0x55 : 0x15)
    }

    static Hide() {
        if !this.panel
            return
        SetTimer(this.tick, 0)
        this.MouseNotifications(false)
        OnMessage(0xFF, this.tick, 0)
        this.panel.Destroy()
        this.panel := 0
        this.text := ""
        this.nextFrame := 0
    }
}
