# aoto-hk の状態チェック。すべて OK なら終了コード 0、NG が 1 つでもあれば 1。
#   powershell -NoProfile -ExecutionPolicy Bypass -File setup\doctor.ps1
param(
    [switch]$BeforeStart, # 初回起動・移設時に限り、起動後のプロセス確認を保留する
    [switch]$Pause    # 結果を表示したあと、Enter を押すまで閉じない
)

. (Join-Path $PSScriptRoot 'common.ps1')

$script:Failed = 0

function Check {
    param([bool]$Ok, [string]$OkText, [string]$NgText)
    if ($Ok) { Write-Result OK $OkText } else { Write-Result NG $NgText; $script:Failed++ }
}

Write-Host "aoto-hk 状態チェック ($script:RepoRoot)"
if ($BeforeStart) { Write-Result INFO '起動前の検証です。起動後に通常の診断も実行してください。' }
Write-Host ''

# --- AutoHotkey 本体 ---------------------------------------------------------
$exe = Resolve-AhkExe
Check ($null -ne $exe) "AutoHotkey v2: $exe" 'AutoHotkey v2 が見つかりません。setup\install.ps1 を実行してください。'

# --- プロファイル ------------------------------------------------------------
$profileName = Get-ActiveProfile
$profilePath = Join-Path $script:RepoRoot "profiles\$profileName.ini"
$profileOk = ($profileName -ne '') -and (Test-Path -LiteralPath $profilePath)
Check $profileOk "プロファイル: $profileName" 'プロファイルが未設定です。setup\install.ps1 -ProfileName home（または work）を実行してください。'
if (-not $profileOk) { $profileName = 'home' }
$config = Get-AotoConfig $profileName

# --- 構文 --------------------------------------------------------------------
if ($exe) {
    $syntax = Test-AhkSyntax $exe (Join-Path $script:RepoRoot 'main.ahk')
    Check $syntax.Ok 'main.ahk の構文' "main.ahk に構文エラーがあります:`n$($syntax.Message)"

    $selfTest = Invoke-AhkSelfTest $exe
    Check $selfTest.Ok '自己診断 (tests\selftest.ahk)' "自己診断に失敗しました:`n$($selfTest.Output)"

    $smoke = Invoke-AhkSmokeTest $exe
    Check $smoke.Ok '起動処理の試運転 (main.ahk /smoke)' "起動処理でエラーが出ました:`n$($smoke.Output)"
}

# --- 文字コード --------------------------------------------------------------
$strictUtf8 = New-Object System.Text.UTF8Encoding($false, $true)
$patterns = @('main.ahk', 'core\*.ahk', 'keyboard\*.ahk', 'gestures\*.ahk', 'tests\*.ahk', 'profiles\*.ini', 'setup\*.ps1', 'docs\*.md', 'AGENTS.md', 'README.md')
$badEncoding = @()
foreach ($pattern in $patterns) {
    foreach ($file in @(Get-ChildItem -Path (Join-Path $script:RepoRoot $pattern) -File -ErrorAction SilentlyContinue)) {
        $bytes = [System.IO.File]::ReadAllBytes($file.FullName)
        try { [void]$strictUtf8.GetString($bytes) } catch { $badEncoding += "$($file.Name)（UTF-8 ではありません）"; continue }
        if ($file.Extension -eq '.ps1') {
            $hasBom = ($bytes.Length -ge 3) -and ($bytes[0] -eq 0xEF) -and ($bytes[1] -eq 0xBB) -and ($bytes[2] -eq 0xBF)
            $hasNonAscii = @($bytes | Where-Object { $_ -gt 127 }).Count -gt 0
            if ($hasNonAscii -and -not $hasBom) { $badEncoding += "$($file.Name)（BOM がありません）" }
        }
    }
}
Check ($badEncoding.Count -eq 0) '文字コード' "文字コードに問題があるファイル: $($badEncoding -join ', ')"

# --- 自動起動 ----------------------------------------------------------------
$mainScript = Join-Path $script:RepoRoot 'main.ahk'
$shortcut = Get-StartupShortcuts | Where-Object { $_.Path -eq (Get-MainShortcutPath) }
$shortcutOk = ($null -ne $shortcut) -and ($shortcut.Arguments.Trim('"') -eq $mainScript) -and ($shortcut.Target -eq $exe) -and (Test-Path -LiteralPath $shortcut.Target)
Check $shortcutOk '自動起動: スタートアップに aoto-hk.lnk があります' '自動起動が未登録、または別の場所を指しています。setup\install.ps1 を実行してください。'

$togglePath = Get-ToggleShortcutPath
if (Test-Path -LiteralPath $togglePath) {
    $shell = New-Object -ComObject WScript.Shell
    $toggle = $shell.CreateShortcut($togglePath)
    $toggleOk = ($toggle.TargetPath -eq $exe) -and ($toggle.Arguments -eq ('"{0}" /toggle' -f $mainScript)) -and
        ($toggle.Hotkey -in @('Alt+Ctrl+F11', 'Ctrl+Alt+F11'))
    Check $toggleOk '起動・終了キー: Ctrl+Alt+F11' '起動・終了キーの登録が不正です。setup\install.ps1 -NoStart で登録し直してください。'
} else {
    Write-Result INFO '起動・終了キーは未登録です。setup\install.ps1 -NoStart で追加できます。'
}

$legacyShortcuts = @(Get-LegacyStartupShortcuts)
Check ($legacyShortcuts.Count -eq 0) '旧スクリプトの自動起動は残っていません' "旧スクリプトの自動起動が残っています（二重に動きます）: $(($legacyShortcuts | ForEach-Object { $_.Name }) -join ', ')"

# --- 動作中のプロセス --------------------------------------------------------
$mainProcesses = @(Get-AhkProcesses $mainScript | Where-Object { $_.CommandLine -notmatch '\s/(toggle|smoke)\s*$' })
if (-not $BeforeStart) {
    Check ($mainProcesses.Count -eq 1) "main.ahk が動作中です (PID $(($mainProcesses | ForEach-Object { $_.ProcessId }) -join ', '))" "main.ahk の動作中プロセスが $($mainProcesses.Count) 個です（1 個が正常）。"
}

$oldKeyboard = @(Get-AhkProcesses 'F13_14_20251116.ahk')
Check ($oldKeyboard.Count -eq 0) '旧キーボードスクリプトは動いていません' '旧キーボードスクリプト (F13_14_20251116.ahk) が動いています。キー割り当てが二重になります。'

# --- UI アクセス -------------------------------------------------------------
if ((Get-ConfigValue $config 'startup' 'ui_access' '0') -eq '1') {
    $uia = Get-AhkUiAccessExe
    if ($uia) {
        Write-Result OK 'UI アクセス版の AutoHotkey があります'
    } else {
        Write-Result INFO 'UI アクセス版がないため通常版を使います。管理者権限の画面ではキー割り当てが効かない場合があります。'
    }
    if (-not $BeforeStart -and $uia -and $mainProcesses.Count -eq 1) {
        $isUia = $mainProcesses[0].CommandLine -like '*_UIA.exe*'
        Check $isUia 'UI アクセス版で動作しています' 'ui_access=1 ですが、通常版で動いています。トレイメニューの「再読込」を試してください。'
    }
}

# --- 従来の MouseGestureL ----------------------------------------------------
$native = (Get-ConfigValue $config 'modules' 'gestures' '0') -eq '1'
$legacy = (Get-ConfigValue $config 'modules' 'legacy_mousegesturel' '0') -eq '1'
Check (-not ($native -and $legacy)) 'ジェスチャー設定に競合はありません' 'gestures と legacy_mousegesturel は同時に有効にできません。'
if ($native -and -not $BeforeStart) {
    $oldGestures = @(Get-AhkProcesses (Join-Path $script:RepoRoot 'MouseGestureL\MouseGestureL.ahk'))
    if ($oldGestures.Count) { Write-Result INFO 'MouseGestureL が稼働中です。トレイから再読込すると v2 に切り替わります。' }
}
if ($legacy) {
    $v1 = Resolve-AhkV1Exe $config
    Check ($null -ne $v1) "AutoHotkey v1: $v1" 'legacy_mousegesturel=1 ですが、AutoHotkey v1 が見つかりません。'
    $gestureScript = Join-Path $script:RepoRoot 'MouseGestureL\MouseGestureL.ahk'
    Check (Test-Path -LiteralPath $gestureScript -PathType Leaf) 'MouseGestureL のスクリプト' 'MouseGestureL.ahk がありません。'
    if (-not $BeforeStart) {
        $mgl = @(Get-AhkProcesses $gestureScript)
        Check ($mgl.Count -eq 1) 'MouseGestureL が動作中です' "MouseGestureL の動作中プロセスが $($mgl.Count) 個です（1 個が正常）。"
    }
}

# --- 参考情報（なくても動く） ------------------------------------------------
Write-Host ''
$scancodeMap = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Keyboard Layout' -ErrorAction SilentlyContinue).'Scancode Map'
if ($scancodeMap) {
    Write-Result INFO 'Scancode Map あり: 無変換・変換は F14 / F15 として届きます'
} else {
    Write-Result INFO 'Scancode Map なし: 無変換・変換を直接受けます'
}
$quickAi = Join-Path $env:USERPROFILE 'Projects\quickAI\trigger.ahk'
if (Test-Path -LiteralPath $quickAi) { Write-Result INFO 'quickAI: あり' } else { Write-Result INFO 'quickAI: なし（該当ジェスチャーは通知を出すだけになります）' }
if (Get-Process -Name 'Clibor' -ErrorAction SilentlyContinue) { Write-Result INFO 'Clibor: 動作中' } else { Write-Result INFO 'Clibor: 動いていません（該当ジェスチャーは効きません）' }

Write-Host ''
if ($script:Failed -eq 0) {
    Write-Host 'すべて OK です。' -ForegroundColor Green
} else {
    Write-Host "NG が $script:Failed 件あります。" -ForegroundColor Red
}
if ($Pause) { Wait-BeforeClose }
if ($script:Failed -eq 0) { exit 0 } else { exit 1 }
