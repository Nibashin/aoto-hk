; ==============================================================================
; IME の制御。
; ==============================================================================

class IME {
    ; state: 0 = IME オフ（半角英数）、1 = IME オン（ひらがな）
    static Set(state, winTitle := "A") {
        hwnd := WinExist(winTitle)
        if !hwnd
            return
        if WinActive(winTitle) {
            ; フォーカスのあるコントロールを対象にする（GUITHREADINFO.hwndFocus）。
            size := 4 + 4 + (A_PtrSize * 6) + 16
            info := Buffer(size, 0)
            NumPut("UInt", size, info, 0)
            if DllCall("GetGUIThreadInfo", "UInt", 0, "Ptr", info) {
                focus := NumGet(info, 8 + A_PtrSize, "Ptr")
                if focus
                    hwnd := focus
            }
        }
        imeWnd := DllCall("imm32\ImmGetDefaultIMEWnd", "Ptr", hwnd, "Ptr")
        if !imeWnd
            return
        ; WM_IME_CONTROL (0x283) / IMC_SETOPENSTATUS (6)。相手が固まっていても待ち続けない。
        DllCall("SendMessageTimeoutW", "Ptr", imeWnd, "UInt", 0x283, "Ptr", 6, "Ptr", state
            , "UInt", 0x2, "UInt", 200, "Ptr*", &result := 0)
    }
}
