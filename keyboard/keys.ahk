; ==============================================================================
; キーボード割り当て（無変換・変換まわり）。
;
; 無変換は F14 と vk1D、変換は F15 と vk1C の両方を受ける。
; レジストリの Scancode Map で F14 / F15 に置き換えている PC でも、
; 置き換えていない PC でも、同じ設定で動く。
; ==============================================================================

class Keyboard {
    static MUHENKAN_KEYS := ["F14", "vk1D"]
    static HENKAN_KEYS := ["F15", "vk1C"]

    ; 変換を押しながらの割り当て。割り当てを変えるときは、この表を編集する。
    ;   [キー, 送るもの, Shift を押しているときに送るもの, 押している修飾キーをそのまま付けるか]
    ; 3 番目と 4 番目は省略できる。
    static LAYER := [
        ; カーソル移動（Ctrl / Alt / Shift / Win を押していれば、それも一緒に送る）
        ["k", "{Up}", "", true],
        ["j", "{Down}", "", true],
        ["h", "{Left}", "", true],
        ["l", "{Right}", "", true],

        ["f", "{vkF3sc029}"],            ; 半角／全角
        ["x", "{BS}", "{Delete}"],       ; 削除
        ["o", "{Enter}", "+{Enter}"],    ; 改行

        ; vim 風の移動（Shift で選択）
        ["w", "^{Right}", "^+{Right}"],  ; 次の単語
        ["b", "^{Left}", "^+{Left}"],    ; 前の単語
        ["0", "{Home}", "+{Home}"],      ; 行頭
        ["4", "{End}", "+{End}"],        ; 行末
        ["g", "^{Home}", "^{End}"],      ; 先頭（Shift で末尾）

        ["u", "^z"],                     ; 元に戻す
        ["r", "^y"],                     ; やり直す
        ["c", "^c"],                     ; コピー
        ["p", "^v"],                     ; 貼り付け
        ["t", "^t"]                      ; 新しいタブ
    ]

    static henkanUsed := false    ; 変換が組み合わせで使われたか
    static lastSideTick := 0
    static initialized := false
    static active := 0
    static watchdog := 0

    static Init() {
        this.active := (*) => !Context.IsPassthrough()
        this.watchdog := ObjBindMethod(this, "ReleaseStuckModifiers")

        ; 登録操作だけは Chrome の素通し設定より優先する。
        HotIf((*) => WinActive("ahk_exe chrome.exe ahk_class Chrome_WidgetWin_1"))
        for left in this.MUHENKAN_KEYS {
            for right in this.HENKAN_KEYS {
                Hotkey(left " & " right, ObjBindMethod(RemoteMac, "Toggle", left, right))
                Hotkey(right " & " left, ObjBindMethod(RemoteMac, "Toggle", right, left))
            }
        }
        HotIf((*) => RemoteMac.Active())
        Hotkey("^!F8", ObjBindMethod(MacPointer, "Toggle"))
        Hotkey("^!+F8", ObjBindMethod(MacPointer, "Stop"))
        Hotkey("$!Tab", (*) => RemoteMac.Dispatch("<^{Tab}"))
        Hotkey("$!+Tab", (*) => RemoteMac.Dispatch("<^+{Tab}"))
        for key in this.HENKAN_KEYS
            Hotkey(key " & m", ObjBindMethod(RemoteMac, "Edit", "m"))

        HotIf(this.active)

        ; 無変換: 単押しで IME オフ
        for key in this.MUHENKAN_KEYS {
            Hotkey(key, (*) => 0)
            Hotkey(key " Up", (*) => this.Tap(0))
        }

        ; 変換: 単押しで IME オン、押しながらで LAYER の割り当て
        for key in this.HENKAN_KEYS {
            Hotkey(key, (*) => this.henkanUsed := false)
            Hotkey(key " Up", ObjBindMethod(this, "HenkanUp"))
            for item in this.LAYER {
                shifted := item.Length >= 3 ? item[3] : ""
                withModifiers := item.Length >= 4 && item[4]
                Hotkey(key " & " item[1], ObjBindMethod(this, "Fire", item[1], item[2], shifted, withModifiers))
            }
        }

        ; マウスのサイドボタンの二重押し防止（0 なら何もしない）
        debounce := 0
        try debounce := Integer(Config.Get("keyboard", "side_button_debounce_ms", "0"))
        if debounce > 0
            for button in ["XButton1", "XButton2"]
                Hotkey(button, ObjBindMethod(this, "SideButton", button, debounce))

        HotIf()
        this.initialized := true
        this.SetWatchdog(true)
    }

    static HenkanUp(*) {
        if !this.henkanUsed
            this.Tap(1)
        this.henkanUsed := false
    }

    static Tap(state) {
        if RemoteMac.held
            return
        if RemoteMac.Active()
            RemoteMac.Dispatch(state ? ">^+j" : ">^+{sc027}")
        else
            IME.Set(state)
    }

    static Fire(key, normal, shifted, withModifiers, *) {
        if RemoteMac.Active()
            return RemoteMac.Edit(key)
        this.henkanUsed := true
        if withModifiers
            Send(this.Modifiers() normal)
        else if shifted != "" && GetKeyState("Shift", "P")
            Send(shifted)
        else
            Send(normal)
    }

    ; 今押されている修飾キーを Send 用の記号にする。
    static Modifiers() {
        modifiers := ""
        if GetKeyState("Ctrl", "P")
            modifiers .= "^"
        if GetKeyState("Alt", "P")
            modifiers .= "!"
        if GetKeyState("Shift", "P")
            modifiers .= "+"
        if GetKeyState("LWin", "P") || GetKeyState("RWin", "P")
            modifiers .= "#"
        return modifiers
    }

    static SideButton(button, debounce, *) {
        now := A_TickCount
        if now - this.lastSideTick < debounce
            return
        this.lastSideTick := now
        Send("{" button "}")
    }

    ; 修飾キーの押しっぱなし対策。
    ; 高速入力時に Send の「キー解放」が取りこぼされ、Ctrl や Shift が固着することがある。
    ; 「論理的には押下中だが、物理的には押されていない」キーを見つけて解放する。
    ; Win と Alt は、押している最中でも OS が解放イベントを出すことがあり判定が当てにならないので対象外。
    static ReleaseStuckModifiers() {
        for key in ["LControl", "RControl", "LShift", "RShift"]
            if GetKeyState(key) && !GetKeyState(key, "P")
                Send("{Blind}{" key " Up}")
    }

    static SetWatchdog(enabled) {
        if this.initialized
            SetTimer(this.watchdog, enabled ? 250 : 0)
    }
}
