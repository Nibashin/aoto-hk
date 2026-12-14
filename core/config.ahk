; ==============================================================================
; 設定の読み込み。
;   profiles\_common.ini → profiles\<プロファイル>.ini → local\local.ini
; の順に読み、後のものが前のものを上書きする。
;
; 書式: [セクション] と キー=値。行頭が ; の行はコメント。行の途中にコメントは書けない。
; AutoHotkey 標準の IniRead は UTF-8 を読めないので、自前で読む。
; ==============================================================================

class Config {
    static data := Map()
    static profile := "home"
    static root := A_ScriptDir    ; 設定を探す起点（テストから差し替えられる）

    static Load() {
        this.data := this.NewMap()
        this.profile := this.ReadActiveProfile()
        this.Merge(this.root "\profiles\_common.ini")
        this.Merge(this.root "\profiles\" this.profile ".ini")
        this.Merge(this.root "\local\local.ini")
    }

    static Get(section, key, default := "") {
        if this.data.Has(section) && this.data[section].Has(key)
            return this.data[section][key]
        return default
    }

    ; セクション全体を Map で返す。なければ空の Map。
    static Section(section) {
        return this.data.Has(section) ? this.data[section] : this.NewMap()
    }

    static Enabled(module) {
        return this.Get("modules", module, "0") = "1"
    }

    ; profiles\ にあるプロファイル名の一覧（_ で始まるファイルは除く）。
    static Profiles() {
        names := []
        Loop Files, this.root "\profiles\*.ini" {
            name := RegExReplace(A_LoopFileName, "\.ini$", "")
            if SubStr(name, 1, 1) != "_"
                names.Push(name)
        }
        return names
    }

    static ReadActiveProfile() {
        state := this.Parse(this.root "\local\state.ini")
        name := (state.Has("state") && state["state"].Has("profile")) ? state["state"]["profile"] : "home"
        return FileExist(this.root "\profiles\" name ".ini") ? name : "home"
    }

    static SetActiveProfile(name) {
        DirCreate(this.root "\local")
        stateFile := FileOpen(this.root "\local\state.ini", "w", "UTF-8-RAW")
        stateFile.Write("[state]`r`nprofile=" name "`r`n")
        stateFile.Close()
    }

    static Merge(path) {
        for section, values in this.Parse(path) {
            if !this.data.Has(section)
                this.data[section] := this.NewMap()
            for key, value in values
                this.data[section][key] := value
        }
    }

    static Parse(path) {
        result := this.NewMap()
        if !FileExist(path)
            return result
        section := ""
        for line in StrSplit(FileRead(path, "UTF-8"), "`n", "`r") {
            line := Trim(line)
            if line = "" || SubStr(line, 1, 1) = ";"
                continue
            if RegExMatch(line, "^\[(.+)\]$", &match) {
                section := Trim(match[1])
                if !result.Has(section)
                    result[section] := this.NewMap()
                continue
            }
            pos := InStr(line, "=")
            if !pos || section = ""
                continue
            result[section][Trim(SubStr(line, 1, pos - 1))] := Trim(SubStr(line, pos + 1))
        }
        return result
    }

    ; キーの大文字・小文字を区別しない Map。
    static NewMap() {
        m := Map()
        m.CaseSense := "Off"
        return m
    }
}
