# aoto-hk セットアップ共通関数。
# Windows PowerShell 5.1 でも動くように書く。
# このフォルダの .ps1 は BOM 付き UTF-8 で保存する（BOM がないと 5.1 で日本語が化ける）。

$ErrorActionPreference = 'Stop'

$script:RepoRoot = Split-Path -Parent $PSScriptRoot

# AutoHotkey が入っていない PC でダウンロードする版。上げるときは 3 つとも更新する。
# SHA-256 は GitHub のリリース情報（gh api repos/AutoHotkey/AutoHotkey/releases）の digest から取る。
$script:AhkVersion = '2.0.31'
$script:AhkZipSha256 = 'ca1a595aca4528755d8d4cd7fed23d497a37bd9a0b6892072612d68dee1bd00a'
$script:AhkZipUrl = "https://github.com/AutoHotkey/AutoHotkey/releases/download/v$($script:AhkVersion)/AutoHotkey_$($script:AhkVersion).zip"

# 切り替え前に自動起動していた旧スクリプト。スタートアップにこれらを指すショートカットがあれば退避する。
$script:LegacyStartupTargets = @('F13_14_20251116.ahk', 'MouseGestureL.ahk')

function Write-Result {
    param([ValidateSet('OK', 'NG', 'INFO')][string]$Level, [string]$Text)
    switch ($Level) {
        'OK'   { Write-Host '[ OK ] ' -ForegroundColor Green -NoNewline }
        'NG'   { Write-Host '[ NG ] ' -ForegroundColor Red -NoNewline }
        'INFO' { Write-Host '[情報] ' -ForegroundColor Cyan -NoNewline }
    }
    Write-Host $Text
}

# UTF-8 の ini を読み、セクション名 → (キー → 値) のハッシュテーブルを返す。
function Read-AotoIni {
    param([string]$Path)
    $result = @{}
    if (-not (Test-Path -LiteralPath $Path)) { return $result }
    $section = ''
    foreach ($raw in [System.IO.File]::ReadAllLines($Path, [System.Text.Encoding]::UTF8)) {
        $line = $raw.Trim()
        if ($line -eq '' -or $line.StartsWith(';')) { continue }
        if ($line -match '^\[(.+)\]$') {
            $section = $Matches[1].Trim()
            if (-not $result.ContainsKey($section)) { $result[$section] = @{} }
            continue
        }
        $pos = $line.IndexOf('=')
        if ($pos -lt 1 -or $section -eq '') { continue }
        $result[$section][$line.Substring(0, $pos).Trim()] = $line.Substring($pos + 1).Trim()
    }
    return $result
}

# 使用中のプロファイル名。未設定なら空文字。
function Get-ActiveProfile {
    $state = Read-AotoIni (Join-Path $script:RepoRoot 'local\state.ini')
    if ($state.ContainsKey('state') -and $state['state'].ContainsKey('profile')) { return $state['state']['profile'] }
    return ''
}

function Set-ActiveProfile {
    param([string]$Name)
    $dir = Join-Path $script:RepoRoot 'local'
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText((Join-Path $dir 'state.ini'), "[state]`r`nprofile=$Name`r`n", $utf8)
}

# _common → プロファイル → local の順に重ねた設定。
function Get-AotoConfig {
    param([string]$ProfileName)
    $config = @{}
    $files = @(
        (Join-Path $script:RepoRoot 'profiles\_common.ini'),
        (Join-Path $script:RepoRoot "profiles\$ProfileName.ini"),
        (Join-Path $script:RepoRoot 'local\local.ini')
    )
    foreach ($file in $files) {
        $ini = Read-AotoIni $file
        foreach ($section in $ini.Keys) {
            if (-not $config.ContainsKey($section)) { $config[$section] = @{} }
            foreach ($key in $ini[$section].Keys) { $config[$section][$key] = $ini[$section][$key] }
        }
    }
    return $config
}

function Get-ConfigValue {
    param($Config, [string]$Section, [string]$Key, [string]$Default = '')
    if ($Config.ContainsKey($Section) -and $Config[$Section].ContainsKey($Key)) { return $Config[$Section][$Key] }
    return $Default
}

# AutoHotkey v2 の通常版の実行ファイル。見つからなければ $null。
function Resolve-AhkExe {
    $candidates = @(
        (Join-Path $script:RepoRoot 'runtime\AutoHotkey64.exe'),
        (Join-Path $env:ProgramFiles 'AutoHotkey\v2\AutoHotkey64.exe')
    )
    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    return $null
}

function Get-AhkUiAccessExe {
    $path = Join-Path $env:ProgramFiles 'AutoHotkey\v2\AutoHotkey64_UIA.exe'
    if (Test-Path -LiteralPath $path) { return $path }
    return $null
}

# AutoHotkey v1 の実行ファイル（従来の MouseGestureL 用）。見つからなければ $null。
function Resolve-AhkV1Exe {
    param([hashtable]$Config)
    # core/legacy.ahk の FindV1 と同じ優先順
    $configured = Get-ConfigValue $Config 'legacy' 'ahk_v1'
    if ($configured -and (Test-Path -LiteralPath $configured -PathType Leaf)) { return $configured }
    $base = Join-Path $env:ProgramFiles 'AutoHotkey'
    if (-not (Test-Path -LiteralPath $base)) { return $null }
    foreach ($dir in Get-ChildItem -LiteralPath $base -Directory -Filter 'v1*') {
        $candidate = Join-Path $dir.FullName 'AutoHotkeyU64.exe'
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    return $null
}

# スクリプトを実行せずに構文だけ検証する。@{ Ok; Message } を返す。
function Test-AhkSyntax {
    param([string]$Exe, [string]$ScriptPath)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Exe
    $psi.Arguments = "/ErrorStdOut=UTF-8 /validate `"$ScriptPath`""
    $psi.UseShellExecute = $false
    $psi.RedirectStandardError = $true
    $psi.RedirectStandardOutput = $true
    $psi.CreateNoWindow = $true
    $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
    $process = [System.Diagnostics.Process]::Start($psi)
    $errorText = $process.StandardError.ReadToEnd()
    $process.WaitForExit()
    $ok = ($process.ExitCode -eq 0) -and [string]::IsNullOrWhiteSpace($errorText)
    return @{ Ok = $ok; Message = $errorText.Trim() }
}

# tests\selftest.ahk を実行する。@{ Ok; Output } を返す。
function Invoke-AhkSelfTest {
    param([string]$Exe)
    return Invoke-AhkCapture $Exe "`"$(Join-Path $script:RepoRoot 'tests\selftest.ahk')`""
}

# main.ahk の起動処理を通しで実行し、すぐ終了させる（main.ahk /smoke）。@{ Ok; Output } を返す。
# 動いている aoto-hk には影響しない。
function Invoke-AhkSmokeTest {
    param([string]$Exe)
    return Invoke-AhkCapture $Exe "`"$(Join-Path $script:RepoRoot 'main.ahk')`" /smoke"
}

# AutoHotkey のスクリプトを実行し、出力と終了コードを受け取る。
function Invoke-AhkCapture {
    param([string]$Exe, [string]$Arguments)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Exe
    $psi.Arguments = "/ErrorStdOut=UTF-8 $Arguments"
    $psi.UseShellExecute = $false
    $psi.RedirectStandardError = $true
    $psi.RedirectStandardOutput = $true
    $psi.CreateNoWindow = $true
    $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $process = [System.Diagnostics.Process]::Start($psi)
    $errorTask = $process.StandardError.ReadToEndAsync()
    $outputTask = $process.StandardOutput.ReadToEndAsync()
    if (-not $process.WaitForExit(30000)) {
        try { $process.Kill() } catch {}
        return @{ Ok = $false; Output = "時間切れ（30 秒）" }
    }
    $text = ($outputTask.Result + $errorTask.Result).Trim()
    return @{ Ok = ($process.ExitCode -eq 0); Output = $text }
}

function Get-StartupDir {
    return [Environment]::GetFolderPath('Startup')
}

# スタートアップフォルダのショートカット一覧（Path / Name / Target / Arguments）。
function Get-StartupShortcuts {
    $shell = New-Object -ComObject WScript.Shell
    $items = @()
    foreach ($file in Get-ChildItem -LiteralPath (Get-StartupDir) -Filter '*.lnk') {
        $link = $shell.CreateShortcut($file.FullName)
        $items += [pscustomobject]@{
            Path      = $file.FullName
            Name      = $file.Name
            Target    = $link.TargetPath
            Arguments = $link.Arguments
        }
    }
    return $items
}

function Get-MainShortcutPath {
    return (Join-Path (Get-StartupDir) 'aoto-hk.lnk')
}

# 本体が終了していても Windows が受け取れるよう、スタートメニューに置く。
function Get-ToggleShortcutPath {
    return (Join-Path ([Environment]::GetFolderPath('Programs')) 'aoto-hk Toggle.lnk')
}

function Set-ToggleShortcut {
    param([string]$Exe)
    $shell = New-Object -ComObject WScript.Shell
    $link = $shell.CreateShortcut((Get-ToggleShortcutPath))
    $link.TargetPath = $Exe
    $link.Arguments = '"{0}\main.ahk" /toggle' -f $script:RepoRoot
    $link.WorkingDirectory = $script:RepoRoot
    $link.Description = 'aoto-hk を起動・終了する'
    $link.Hotkey = 'CTRL+ALT+F11'
    $link.Save()
}

# 旧スクリプトを指しているショートカットだけを返す。
function Get-LegacyStartupShortcuts {
    return @(Get-StartupShortcuts | Where-Object {
        $leaf = Split-Path -Leaf $_.Target
        $script:LegacyStartupTargets -contains $leaf
    })
}

# コマンドラインに指定の文字列を含む AutoHotkey プロセス。
function Get-AhkProcesses {
    param([string]$CommandLineContains)
    return @(Get-CimInstance Win32_Process -Filter "Name like 'AutoHotkey%'" | Where-Object {
        $_.CommandLine -and $_.CommandLine.ToLower().Contains($CommandLineContains.ToLower())
    })
}

function Wait-BeforeClose {
    Write-Host ''
    Read-Host 'Enter キーで閉じます' | Out-Null
}
