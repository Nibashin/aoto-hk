#Requires AutoHotkey v1.1.33+
#NoEnv
#SingleInstance Force
#Include %A_ScriptDir%\MacRemote.ahk
SetBatchLines, -1
CoordMode, Mouse, Screen

; Local position indicator for absolute mouse mode only.
; The transparent center leaves the real hot spot unobstructed.
Gui, Ring:New, +HwndringId +AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x08080020
Gui, Ring:Color, 00E5FF
Gui, Ring:Show, Hide w29 h29, AotoHK Pointer
outer := DllCall("gdi32\CreateEllipticRgn", "Int",0, "Int",0, "Int",29, "Int",29, "Ptr")
inner := DllCall("gdi32\CreateEllipticRgn", "Int",3, "Int",3, "Int",26, "Int",26, "Ptr")
shape := DllCall("gdi32\CombineRgn", "Ptr",outer, "Ptr",outer, "Ptr",inner, "Int",4)
DllCall("gdi32\DeleteObject", "Ptr",inner)
if (!shape || !DllCall("SetWindowRgn", "Ptr",ringId, "Ptr",outer, "Int",1))
    ExitApp, 1
DetectHiddenWindows, On
WinSet, Transparent, 230, ahk_id %ringId%
if (A_Args[1] = "/test") {
    WinGet, style, ExStyle, ahk_id %ringId%
    if ((style & 0x08080020) != 0x08080020)
        ExitApp, 2
    outer := DllCall("gdi32\CreateRectRgn", "Int",0, "Int",0, "Int",0, "Int",0, "Ptr")
    DllCall("GetWindowRgn", "Ptr", ringId, "Ptr", outer)
    if (DllCall("gdi32\PtInRegion", "Ptr",outer, "Int",14, "Int",14) || !DllCall("gdi32\PtInRegion", "Ptr",outer, "Int",14, "Int",1))
        ExitApp, 3
    FileAppend, PASS`n, *
    ExitApp, 0
}
enabled := true
SetTimer, UpdatePointer, 15
return

#If MacActive()
^!+F8::ExitApp
^!F8::
    enabled := !enabled
    SetTimer, UpdatePointer, % enabled ? 15 : "Off"
    if (!enabled)
        Gosub, HidePointer
    KeyWait, F8
return
#If

UpdatePointer:
    Critical
    hwnd := DllCall("GetForegroundWindow", "Ptr")
    if (!enabled || !hwnd || !MacRegistered(hwnd))
        Goto, HidePointer
    MouseGetPos, x, y, under
    if (under != hwnd && under != ringId)
        Goto, HidePointer
    if (!shown || x != prevX || y != prevY) {
        ; SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW
        shown := DllCall("SetWindowPos", "Ptr",ringId, "Ptr",-1, "Int",x-14, "Int",y-14, "Int",0, "Int",0, "UInt",0x51)
        prevX := x, prevY := y
    }
return

HidePointer:
    if (shown)
        Gui, Ring:Hide
    shown := false
return
