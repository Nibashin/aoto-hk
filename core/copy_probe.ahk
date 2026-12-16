; RB↓ の切り分け専用。クリップボードは開かず、更新番号の変化だけを観測する。
class CopyProbe {
    static last := 0
    static pending := 0
    static timer := (*) => CopyProbe.Poll()

    static Downward(dx, dy) => dy >= 12 && dy >= Abs(dx)

    static Sequence() => DllCall("GetClipboardSequenceNumber", "UInt")

    static Result(before, after, elapsed) {
        if !before || !after
            return "unknown"
        if before != after
            return "changed"
        return elapsed >= 1500 ? "unchanged" : ""
    }

    static Skip(session, reason) {
        this.Write("skip=" reason " path=" session.track.path " side_px=" session.track.sidePx " active=" session.wasActive)
    }

    static SendCopy(session, keys) {
        if this.pending
            this.Finish("next-copy")
        if !WinActive(session.hwnd) || Context.IsPassthrough() || RemoteMac.Active() {
            this.Skip(session, "focus-or-mode")
            return
        }
        now := A_TickCount
        gap := this.last ? (now - this.last) & 0xFFFFFFFF : -1
        this.last := now
        info := "sent=" keys " gap_ms=" gap " active=" session.wasActive
            . " side_px=" session.track.sidePx " busy=" (!!DllCall("GetOpenClipboardWindow", "Ptr"))
        seq := this.Sequence()
        try GestureActions.SendKeys(session, keys)
        catch as err {
            this.Write("send-error")
            throw err
        }
        this.pending := {seq: seq, start: now, info: info}
        SetTimer(this.timer, 20)
        this.Poll()
        Critical("Off")
    }

    static Poll() {
        Critical()
        if !this.pending
            return
        result := this.Result(this.pending.seq, this.Sequence(), (A_TickCount - this.pending.start) & 0xFFFFFFFF)
        if result != ""
            this.Finish(result)
    }

    static Paste() {
        if !this.pending
            return
        this.pending.info .= " paste_ms=" ((A_TickCount - this.pending.start) & 0xFFFFFFFF)
            . " changed_at_paste=" (this.pending.seq != this.Sequence())
    }

    static Finish(result) {
        SetTimer(this.timer, 0)
        item := this.pending
        this.pending := 0
        this.Write(item.info " result=" result " elapsed_ms=" ((A_TickCount - item.start) & 0xFFFFFFFF))
    }

    static Write(line) {
        try {
            file := Config.root "\local\rb-copy.log"
            if FileExist(file) && FileGetSize(file) > 65536
                FileMove(file, file ".1", true)
            FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") " " line "`n", file, "UTF-8")
        }
    }
}
