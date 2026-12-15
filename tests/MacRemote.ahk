#Requires AutoHotkey v1.1
#NoEnv
#NoTrayIcon
#Include %A_ScriptDir%\..\MacRemote.ahk
Gui, One:New, +Hwndone, Session
Gui, Two:New, +Hwndtwo, Session
Check(!MacRegistered(one), "initial state")
Check(MacToggleWindow(one) = "Mac ON", "register")
Check(MacRegistered(one) && !MacRegistered(two), "window isolation")
Check(!MacActive(one), "background blocked")
DllCall("SetWindowText", "Ptr", one, "Str", "Other tab")
Check(!MacRegistered(one), "other tab")
DllCall("SetWindowText", "Ptr", one, "Str", "Session")
Check(MacRegistered(one), "return to tab")
MacToggleWindow(two)
Check(!MacRegistered(one) && MacRegistered(two), "replace")
Check(MacToggleWindow(two) = "Mac OFF" && !MacRegistered(two), "disable")
MacToggleWindow(one)
Gui, One:Destroy
Check(!MacRegistered(one), "close")
for _, keys in [">^+6", ">^+7", ">^+8", ">^+9", "{F11}", ">^<^f", "<^{Tab}", "<^+{Tab}", "<^{sc01A}"]
    Check(MacScreenAction(keys), "screen " keys)
for _, keys in ["<^c", "<^v", "<^{Space}", ">^{Space}", ">^+j", "{Left}", "<^{vkDB}", "{Enter}"]
    Check(!MacScreenAction(keys), "ordinary " keys)
Check(!MacSend(">^+9", two), "inactive gesture rejected")
Check(MacSequence(">^<^f") = "{RCtrl down}{LCtrl down}f{LCtrl up}{RCtrl up}", "fullscreen")
for _, digit in [6, 7, 8, 9]
    Check(MacSequence(">^+" digit) = ("{RCtrl down}{LShift down}" digit "{LShift up}{RCtrl up}"), "Mission Control " digit)
Check(MacSequence("<^c") = "{LCtrl down}c{LCtrl up}", "copy")
for key, expected in {h:"{Left}", j:"{Down}", k:"{Up}", l:"{Right}", w:"!{Right}", b:"!{Left}", 0:"<^{Left}", 4:"<^{Right}", g:"<^{Up}", x:"{BS}", o:"{Enter}", f:">^{Space}", u:"<^z", r:"<^+z", c:"<^c", p:"<^v", t:"<^t"}
    Check(MacEditKey(key . "", false, "") = expected, "F15 " key)
Check(MacEditKey("0", true, "+") = "+<^{Left}", "select line")
Check(MacEditKey("g", true, "+") = "<^{Down}", "document end")
Check(MacEditKey("w", true, "+") = "+!{Right}", "select word")
Check(MacEditKey("x", true, "+") = "{Delete}", "delete")
FileAppend, PASS`n, *
ExitApp, 0

Check(ok, label) {
    if (!ok) {
        FileAppend, FAIL %label%`n, *
        ExitApp, 1
    }
}
