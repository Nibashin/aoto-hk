; ==============================================================================
; エクスプローラー経由でプログラムを起動する。
; aoto-hk が UI アクセス版で動いていても、起動されたプログラムは通常の権限になる。
;   ShellRun(ファイル, 引数, 作業フォルダ, 操作, 表示方法)
; ==============================================================================

ShellRun(params*) {
    shellWindows := ComObject("Shell.Application").Windows
    desktop := shellWindows.FindWindowSW(0, 0, 8, 0, 1)    ; SWC_DESKTOP, SWFO_NEEDDISPATCH
    browser := ComObjQuery(desktop
        , "{4C96BE40-915C-11CF-99D3-00AA004AE837}"    ; SID_STopLevelBrowser
        , "{000214E2-0000-0000-C000-000000000046}")   ; IID_IShellBrowser
    ComCall(15, browser, "Ptr*", view := ComValue(13, 0))    ; IShellBrowser.QueryActiveShellView
    NumPut("Int64", 0x20400, "Int64", 0x46000000000000C0, iidDispatch := Buffer(16))
    ComCall(15, view, "UInt", 0, "Ptr", iidDispatch, "Ptr*", folderView := ComValue(9, 0))    ; IShellView.GetItemObject
    folderView.Application.ShellExecute(params*)
}
