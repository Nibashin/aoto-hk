; Shared by the keyboard script and MouseGestureL (AutoHotkey v1 Unicode).
; A window property disappears with the Chrome window. The hidden owner
; disappears with the keyboard process and stores the registered tab title.
MacOwner(hwnd) {
    return DllCall("GetProp", "Ptr", hwnd, "Str", "AotoHK.RemoteMac.v1", "Ptr")
}

MacTitle(hwnd) {
    VarSetCapacity(buf, 8192, 0)
    n := DllCall("GetWindowText", "Ptr", hwnd, "Str", buf, "Int", 4096)
    return n && n < 4095 ? buf : ""
}

MacActive(target := 0) {
    hwnd := DllCall("GetForegroundWindow", "Ptr")
    if (!hwnd || (target && target != hwnd))
        return false
    return MacRegistered(hwnd)
}

MacRegistered(hwnd) {
    owner := MacOwner(hwnd)
    if (!owner || !DllCall("IsWindow", "Ptr", owner))
        return false
    title := MacTitle(owner)
    return title != "" && title == MacTitle(hwnd)
}

MacToggle() {
    hwnd := WinActive("ahk_exe chrome.exe ahk_class Chrome_WidgetWin_1")
    if (!hwnd)
        return "Chrome only"
    return MacToggleWindow(hwnd)
}

MacToggleWindow(hwnd) {
    static registered := 0, owner := 0
    title := MacTitle(hwnd)
    if (!title)
        return "No window title"
    previous := registered && MacOwner(registered) = owner
    if (previous)
        DllCall("RemoveProp", "Ptr", registered, "Str", "AotoHK.RemoteMac.v1", "Ptr")
    if (previous && registered = hwnd) {
        registered := 0
        return "Mac OFF"
    }
    registered := 0
    if (!owner) {
        Gui, MacTag:New, +Hwndtag +ToolWindow, %title%
        owner := tag
    }
    DllCall("SetWindowText", "Ptr", owner, "Str", title)
    if (!DllCall("SetProp", "Ptr", hwnd, "Str", "AotoHK.RemoteMac.v1", "Ptr", owner))
        return "Mac registration failed"
    registered := hwnd
    return "Mac ON"
}

; Chrome Remote Desktop maps ControlLeft to MetaLeft. ControlRight stays Control.
; SendInput does not understand the left/right hotkey prefixes directly.
MacSequence(keys) {
    down := "", up := ""
    while (RegExMatch(keys, "^(<\^|>\^|!|\+)", m)) {
        key := m = "<^" ? "LCtrl" : m = ">^" ? "RCtrl" : m = "!" ? "LAlt" : "LShift"
        down .= "{" key " down}"
        up := "{" key " up}" up
        keys := SubStr(keys, StrLen(m) + 1)
    }
    return down . keys . up
}

MacSend(keys, target := 0) {
    if (target = 0)
        target := DllCall("GetForegroundWindow", "Ptr")
    if (!keys || !target || !MacActive(target))
        return false
    if (keys = ">^{Space}") {
        ; Give the remote host distinct Control and Space events.
        SetKeyDelay, 20, 25
        SendEvent, % MacSequence(keys)
    } else {
        SendInput, % MacSequence(keys)
    }
    if MacScreenAction(keys)
        MacPausePointer(target)
    return true
}

MacScreenAction(keys) {
    ; Spaces, App Expose, Mission Control, desktop, fullscreen, app/window switches.
    static actions := {">^+6":1, ">^+7":1, ">^+8":1, ">^+9":1, "{F11}":1
        , ">^<^f":1, "<^{Tab}":1, "<^+{Tab}":1, "<^{sc01A}":1}
    return actions.HasKey(keys)
}

MacPausePointer(target) {
    global MacPauseTarget
    static pauseMs := 570
    MacPauseTarget := target
    release := Func("MacResumePointer")
    watch := Func("MacCheckPointerFocus")
    SetTimer, % release, % -pauseMs
    SetTimer, % watch, 30
    BlockInput, MouseMove
}

MacCheckPointerFocus() {
    global MacPauseTarget
    if !MacActive(MacPauseTarget)
        MacResumePointer()
}

MacResumePointer() {
    global MacPauseTarget
    BlockInput, MouseMoveOff
    release := Func("MacResumePointer")
    watch := Func("MacCheckPointerFocus")
    SetTimer, % watch, Off
    SetTimer, % release, Off
    MacPauseTarget := 0
}

MacEditKey(key, shift, modifiers) {
    static arrows := {h:"Left", j:"Down", k:"Up", l:"Right"}
    static moves := {w:"!{Right}", b:"!{Left}", 0:"<^{Left}", 4:"<^{Right}", o:"{Enter}"}
    static commands := {u:"<^z", r:"<^+z", c:"<^c", p:"<^v", t:"<^t", f:">^{Space}"}
    if arrows.HasKey(key)
        return modifiers . "{" . arrows[key] . "}"
    if moves.HasKey(key)
        return (shift ? "+" : "") . moves[key]
    if (key = "g")
        return shift ? "<^{Down}" : "<^{Up}"
    if (key = "x")
        return shift ? "{Delete}" : "{BS}"
    return commands[key]
}

MacEdit(key) {
    if !MacActive()
        return false
    mods := ""
    for name, symbol in {LControl:"<^", RControl:">^", Shift:"+", Alt:"!"}
        if GetKeyState(name, "P")
            mods .= symbol
    MacSend(MacEditKey(key, GetKeyState("Shift", "P"), mods))
    return true
}
