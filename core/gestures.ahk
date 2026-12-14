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

    static Resolve(start, target) {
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

; 40px ごとに原点を進める。高速移動で飛び越した分も同方向の入力にする。
class GesturePath {
    path := ""
    cancelled := false

    __New(x, y) {
        this.x := x
        this.y := y
    }

    Move(x, y) {
        while !this.cancelled {
            dx := x - this.x
            dy := y - this.y
            distance := Max(Abs(dx), Abs(dy))
            if distance < 40
                break
            if StrLen(this.path) >= 4 {
                this.cancelled := true
                break
            }
            this.path .= Abs(dx) >= Abs(dy) ? (dx > 0 ? "→" : "←") : (dy > 0 ? "↓" : "↑")
            this.x += dx * 40 / distance
            this.y += dy * 40 / distance
        }
    }

    Hint(entries) {
        if this.cancelled
            return "取り消し"
        hint := this.path
        if entries.Has(this.path)
            hint .= "  " entries[this.path].label
        for path, entry in entries
            if path != this.path && InStr(path, this.path) = 1
                hint .= "`n" path "  " entry.label
        return Trim(hint, "`n")
    }
}
