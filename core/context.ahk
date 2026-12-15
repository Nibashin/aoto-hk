; ==============================================================================
; 対象外ウィンドウの判定。
; 設定の [passthrough] に書いたウィンドウが前面にある間は、割り当てを無効にする。
; ==============================================================================

class Context {
    static patterns := []

    static Load() {
        this.patterns := []
        for name, pattern in Config.Section("passthrough")
            if pattern != ""
                this.patterns.Push(pattern)
    }

    static IsPassthrough() {
        if RemoteMac.Active()
            return false
        for pattern in this.patterns
            if WinActive(pattern)
                return true
        return false
    }
}
