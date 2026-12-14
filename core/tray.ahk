; ==============================================================================
; トレイメニュー。
; ==============================================================================

class Tray {
    static SUSPEND_ITEM := "一時停止／再開`tCtrl+Alt+F12"

    static Build() {
        ; 変数名に menu は使わない（Menu クラスと同じ名前になり、Menu() が呼べなくなる）。
        root := A_TrayMenu
        root.Delete()

        profiles := Menu()
        for name in Config.Profiles() {
            profiles.Add(name, ObjBindMethod(App, "SwitchProfile", name))
            if name = Config.profile
                profiles.Check(name)
        }
        root.Add("プロファイル", profiles)
        root.Add("再読込", (*) => Reload())
        root.Add(this.SUSPEND_ITEM, (*) => App.ToggleSuspend())
        root.Add()
        root.Add("更新を取り込む", ObjBindMethod(App, "Update"))
        root.Add("状態チェック", ObjBindMethod(App, "Doctor"))
        root.Add()
        root.Add("終了", (*) => ExitApp())

        A_IconTip := "aoto-hk [" Config.profile "]"
    }

    static ShowSuspended(suspended) {
        if suspended
            A_TrayMenu.Check(this.SUSPEND_ITEM)
        else
            A_TrayMenu.Uncheck(this.SUSPEND_ITEM)
        A_IconTip := "aoto-hk [" Config.profile "]" (suspended ? " 一時停止中" : "")
    }
}
