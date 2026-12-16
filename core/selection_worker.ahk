#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
; 診断時だけ本体から起動する。UI Automation の応答待ちを入力処理から隔離する。
if A_Args.Length != 1 || !IsInteger(A_Args[1])
    ExitApp(1)
parentWindow := Integer(A_Args[1])
try {
    reader := SelectionReader()
    OnMessage(0x8001, ReadSelection)
    if !DllCall("SetProp", "Ptr", parentWindow, "Str", "aoto-hk.Selection", "Ptr", A_ScriptHwnd)
        ExitApp(1)
    SetTimer(CheckParent, 500)
} catch {
    ExitApp(1)
}

CheckParent() {
    if DllCall("GetProp", "Ptr", parentWindow, "Str", "aoto-hk.Selection", "Ptr") != A_ScriptHwnd
        ExitApp()
}

ReadSelection(target, source, *) {
    if source != parentWindow || !target || !WinActive(target)
        return 0
    try {
        result := reader.Focused()
        return WinActive(target) ? result : 0
    }
    return 0
}

; 0=不明、1=選択なし、2=選択あり。文字列や選択位置は取得しない。
class SelectionReader {
    __New() {
        this.uia := ComObject("{e22ad333-b25f-460c-83d0-0581107395c9}", "{34723aff-0c9d-49d0-9896-7ab52df8cd8a}")
        ComCall(61, this.uia, "Int", 200) ; IUIAutomation2.ConnectionTimeout
        ComCall(63, this.uia, "Int", 200) ; TransactionTimeout
        this.textIID := Buffer(16)
        DllCall("ole32\CLSIDFromString", "Str", "{32eba289-3583-42c9-9c59-3b6d9a1e9b6a}", "Ptr", this.textIID, "HRESULT")
    }

    Focused() {
        ComCall(8, this.uia, "Ptr*", &element := 0) ; GetFocusedElement
        if !element
            return 0
        try return this.Read(element)
        finally ObjRelease(element)
    }

    Read(element) {
        ComCall(35, element, "Int*", &password := 0)
        if password
            return 0
        ; GetCurrentPatternAs(UIA_TextPatternId, IUIAutomationTextPattern)
        ComCall(14, element, "Int", 10014, "Ptr", this.textIID, "Ptr*", &pattern := 0)
        if !pattern
            return 0
        try {
            ComCall(8, pattern, "Int*", &supported := 0)
            if !supported
                return 0
            ComCall(5, pattern, "Ptr*", &ranges := 0) ; GetSelection
            if !ranges
                return 0
            try {
                ComCall(3, ranges, "Int*", &count := 0)
                loop count {
                    ComCall(4, ranges, "Int", A_Index - 1, "Ptr*", &span := 0)
                    if !span
                        return 0
                    try {
                        ; CompareEndpoints(Start, same range, End)。キャレットだけなら等しい。
                        ComCall(5, span, "Int", 0, "Ptr", span, "Int", 1, "Int*", &diff := 0)
                        if diff
                            return 2
                    } finally ObjRelease(span)
                }
                return 1
            } finally ObjRelease(ranges)
        } finally ObjRelease(pattern)
    }
}
