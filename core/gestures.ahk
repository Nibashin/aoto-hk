; 設定ファイルの各行を現在のアプリに登録する。
G(start, path, label, action) {
    GestureBook.Add(start, path, label, action)
}

GApp(criteria, inherit := true) {
    GestureBook.current := {criteria: criteria, inherit: inherit, entries: Map()}
    GestureBook.apps.Push(GestureBook.current)
}

class GestureBook {
    static buttons := Map("RB", "RButton", "MB", "MButton", "X1B", "XButton1", "X2B", "XButton2")

    static Load() {
        this.apps := []
        this.keys := Map()
        this.common := this.current := {entries: Map()}
        #Include ..\gestures\default.ahk
        #Include ..\gestures\Claude.ahk
        #Include ..\gestures\Gemini.ahk
        #Include ..\gestures\GitBash.ahk
        #Include ..\gestures\Excel.ahk
        #Include ..\gestures\PureRef.ahk
        this.remote := this.current := {entries: Map()}
        #Include ..\gestures\RemoteMac.ahk
        this.overrides := this.current := {entries: Map()}
        if Config.profile = "home" {
            #Include *i ..\gestures\@home.ahk
        } else if Config.profile = "work" {
            #Include *i ..\gestures\@work.ahk
        }
    }

    static Add(start, path, label, action) {
        parts := StrSplit(start, "+")
        base := parts[parts.Length]
        key := this.buttons.Get(base, base)
        if !GetKeyVK(key) || !RegExMatch(path, "^(?:[↑↓←→]{1,4}|LB|WheelUp|WheelDown)$")
            throw ValueError("ジェスチャーの指定が不正です: " start " " path)
        this.keys[base] := key
        entries := this.current.entries
        if !entries.Has(start)
            entries[start] := Map()
        if entries[start].Has(path)
            throw ValueError("ジェスチャーが重複しています: " start " " path)
        entries[start][path] := {label: label, action: action}
    }

    static Matches(criteria, target) {
        return (!criteria.HasOwnProp("exe") || criteria.exe = target.exe)
            && (!criteria.HasOwnProp("cls") || criteria.cls = target.cls)
            && (!criteria.HasOwnProp("title") || InStr(target.title, criteria.title))
    }

    static Resolve(start, target, remote := false) {
        if remote
            return this.remote.entries.Get(start, Map())
        entries := this.common.entries.Get(start, Map()).Clone()
        for path, entry in this.overrides.entries.Get(start, Map())
            entries[path] := entry
        for appRule in this.apps {
            if !this.Matches(appRule.criteria, target)
                continue
            result := appRule.inherit ? entries : Map()
            for path, entry in appRule.entries.Get(start, Map())
                result[path] := entry
            return result
        }
        return entries
    }
}

; MouseGestureL の MG_Recognition（4方向、FirstLongOnly=1）。
; 押下位置、直近の移動検出点、現在の方向の起点を別々に保持する。
class GesturePath {
    static interval := 20
    path := ""
    cancelled := false
    previous := ""
    doubled := false

    static copyTurnPx := 160
    sidePx := 0

    __New(x, y, start := "") {
        this.start := start
        this.startX := this.originX := this.x := x
        this.startY := this.originY := this.y := y
    }

    Move(x, y) {
        if this.cancelled || (x - this.startX)**2 + (y - this.startY)**2 < 12**2
            return
        dx := x - this.x
        dy := y - this.y
        horizontal := Abs(dx) > Abs(dy)
        if this.start = "RB" && this.path = "↓" && horizontal {
            ; 未確定なら基点を動かさず、最後の下方向検出点からの横幅で判定。
            if Abs(dx) > Abs(this.sidePx)
                this.sidePx := dx
            if Abs(dx) < GesturePath.copyTurnPx
                return
        }
        if dx**2 + dy**2 < 40**2
            return

        direction := horizontal ? (dx > 0 ? "→" : "←") : (dy > 0 ? "↓" : "↑")
        turn := direction != this.previous
        longMove := horizontal ? Abs(x - this.originX) >= 800 : Abs(y - this.originY) >= 500
        if turn || (!this.doubled && longMove) {
            if StrLen(this.path) >= 4 {
                this.cancelled := true
                return
            }
            this.path .= direction
            this.previous := direction
            this.doubled := !turn
            this.originX := this.x
            this.originY := this.y
        }
        ; 同方向で矢印が増えない場合も、次の方向判定は今回の座標から。
        this.x := x
        this.y := y
    }

    Hint(entries, showList := false) {
        if this.cancelled
            return "取り消し"
        hint := this.path
        if entries.Has(this.path)
            hint .= " : " entries[this.path].label
        if !showList
            return hint
        for path, entry in entries
            if path != this.path && InStr(path, this.path) = 1
                hint .= "`n" path "  " entry.label
        return Trim(hint, "`n")
    }
}
