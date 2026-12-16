# aoto-hk の自動起動を外して停止する。
#   powershell -NoProfile -ExecutionPolicy Bypass -File setup\uninstall.ps1 -RestoreLegacy
#
# -RestoreLegacy を付けると、install.ps1 が退避した旧スクリプトのショートカットを
# スタートアップへ戻し、旧スクリプトを起動する（切り替え前の状態に戻す）。
param(
    [switch]$RestoreLegacy
)

. (Join-Path $PSScriptRoot 'common.ps1')

# 自動起動を外す
$shortcut = Get-MainShortcutPath
if (Test-Path -LiteralPath $shortcut) {
    Remove-Item -LiteralPath $shortcut -Force
    Write-Result OK '自動起動を外しました'
} else {
    Write-Result INFO '自動起動は登録されていませんでした'
}

$toggleShortcut = Get-ToggleShortcutPath
if (Test-Path -LiteralPath $toggleShortcut) {
    Remove-Item -LiteralPath $toggleShortcut
    Write-Result OK '起動・終了キーの登録を外しました'
}

# 動いている main.ahk を止める
foreach ($process in @(Get-AhkProcesses (Join-Path $script:RepoRoot 'main.ahk'))) {
    try {
        Stop-Process -Id $process.ProcessId -Force
        Write-Result OK "main.ahk を停止しました (PID $($process.ProcessId))"
    } catch {
        Write-Result NG "main.ahk を停止できませんでした (PID $($process.ProcessId))。トレイアイコンから「終了」を選んでください。"
    }
}

if (-not $RestoreLegacy) {
    Write-Result INFO 'MouseGestureL が動いている場合は、そのまま動き続けます。'
    exit 0
}

# 旧スクリプトのショートカットを戻す
$backup = Join-Path $script:RepoRoot 'local\backup\startup'
$links = @(Get-ChildItem -LiteralPath $backup -Filter '*.lnk' -ErrorAction SilentlyContinue)
if ($links.Count -eq 0) {
    Write-Result NG "退避したショートカットがありません ($backup)。"
    exit 1
}
$shell = New-Object -ComObject WScript.Shell
foreach ($file in $links) {
    $destination = Join-Path (Get-StartupDir) $file.Name
    Move-Item -LiteralPath $file.FullName -Destination $destination -Force
    $link = $shell.CreateShortcut($destination)
    if (-not (Test-Path -LiteralPath $link.TargetPath)) {
        # 旧スクリプトが archive\ へ移動済みなら、そちらを指すように直す。
        $archived = Join-Path $script:RepoRoot (Join-Path 'archive' (Split-Path -Leaf $link.TargetPath))
        if (Test-Path -LiteralPath $archived) {
            $link.TargetPath = $archived
            $link.WorkingDirectory = Split-Path -Parent $archived
            $link.Save()
        } else {
            Write-Result NG "$($file.Name) の指す先が見つかりません: $($link.TargetPath)"
            continue
        }
    }
    Write-Result OK "ショートカットを戻しました: $($file.Name)"
    # すでに動いているもの（MouseGestureL など）は起動し直さない。
    if (@(Get-AhkProcesses $link.TargetPath).Count -eq 0) {
        Start-Process -FilePath $link.TargetPath -WorkingDirectory $link.WorkingDirectory
        Write-Result OK "起動しました: $(Split-Path -Leaf $link.TargetPath)"
    }
}
