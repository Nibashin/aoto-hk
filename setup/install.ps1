# aoto-hk を導入する。何度実行しても同じ結果になる。管理者権限は不要。
#   powershell -NoProfile -ExecutionPolicy Bypass -File setup\install.ps1 -ProfileName home
#
# やること:
#   1. AutoHotkey v2 を探す（なければ公式リリースから runtime\ へ取得し、SHA-256 を照合する）
#   2. 使うプロファイルを local\state.ini に保存する
#   3. main.ahk の構文を検証する（通らなければ何も変更しない）
#   4. 自動起動と、起動・終了キーのショートカットを作る
#   5. 旧スクリプトを指すショートカットを local\backup\startup\ へ退避する
#   6. 旧キーボードスクリプトを止め、起動前の診断を通して main.ahk を起動する
#   7. doctor.ps1 で確認する
param(
    [string]$ProfileName,    # home / work。2 回目以降は省略すると今の設定のまま
    [switch]$Interactive,    # setup.cmd からの初回導入時はプロファイルを対話で選ぶ
    [switch]$NoStart         # ショートカットの登録だけ行い、今は起動しない（旧スクリプトも止めない）
)

. (Join-Path $PSScriptRoot 'common.ps1')

function Install-AhkRuntime {
    $runtime = Join-Path $script:RepoRoot 'runtime'
    if (-not (Test-Path -LiteralPath $runtime)) { New-Item -ItemType Directory -Path $runtime | Out-Null }
    $zip = Join-Path $runtime "AutoHotkey_$($script:AhkVersion).zip"
    Write-Host "AutoHotkey $($script:AhkVersion) を取得します: $($script:AhkZipUrl)"
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $script:AhkZipUrl -OutFile $zip -UseBasicParsing
    $hash = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower()
    if ($hash -ne $script:AhkZipSha256) {
        Remove-Item -LiteralPath $zip -Force
        throw "ダウンロードしたファイルの SHA-256 が一致しません（期待 $($script:AhkZipSha256)、実際 $hash）。中止します。"
    }
    Expand-Archive -LiteralPath $zip -DestinationPath $runtime -Force
    Remove-Item -LiteralPath $zip -Force
    $exe = Join-Path $runtime 'AutoHotkey64.exe'
    if (-not (Test-Path -LiteralPath $exe)) { throw "展開後に $exe が見つかりません。" }
    return $exe
}

Write-Host "aoto-hk を導入します ($script:RepoRoot)"
Write-Host ''

if ($Interactive -and -not $ProfileName -and -not (Get-ActiveProfile)) {
    Write-Host 'ログオン時の自動起動と、起動・終了キー Ctrl+Alt+F11 を登録します。'
    Write-Host 'AutoHotkey v2 がなければ、このフォルダにダウンロードします。'
    do {
        $choice = Read-Host '1 = 自宅 PC、2 = 貸与 PC、Enter = 中止'
        if (-not $choice) { exit 1 }
        if ($choice -eq '1') { $ProfileName = 'home' }
        if ($choice -eq '2') { $ProfileName = 'work' }
    } until ($ProfileName)
}

# 1. AutoHotkey 本体
$exe = Resolve-AhkExe
if (-not $exe) { $exe = Install-AhkRuntime }
Write-Result OK "AutoHotkey v2: $exe"

# 2. プロファイル
$available = @(Get-ChildItem -LiteralPath (Join-Path $script:RepoRoot 'profiles') -Filter '*.ini' |
    Where-Object { -not $_.BaseName.StartsWith('_') } | ForEach-Object { $_.BaseName })
if ($ProfileName) {
    if ($available -notcontains $ProfileName) {
        Write-Result NG "プロファイル '$ProfileName' はありません。使えるもの: $($available -join ', ')"
        exit 1
    }
    Set-ActiveProfile $ProfileName
} elseif (-not (Get-ActiveProfile)) {
    Write-Result NG "初回は -ProfileName を指定してください。使えるもの: $($available -join ', ')"
    exit 1
}
Write-Result OK "プロファイル: $(Get-ActiveProfile)"

# 3. 構文の検証（通らなければ、ここから先の変更は行わない）
$mainScript = Join-Path $script:RepoRoot 'main.ahk'
$syntax = Test-AhkSyntax $exe $mainScript
if (-not $syntax.Ok) {
    Write-Result NG "main.ahk に構文エラーがあるため中止します:`n$($syntax.Message)"
    exit 1
}
Write-Result OK 'main.ahk の構文'

# 4. スタートアップのショートカット
$shell = New-Object -ComObject WScript.Shell
$link = $shell.CreateShortcut((Get-MainShortcutPath))
$link.TargetPath = $exe
$link.Arguments = "`"$mainScript`""
$link.WorkingDirectory = $script:RepoRoot
$link.Description = 'aoto-hk'
$link.Save()
Write-Result OK "自動起動を登録しました: $(Get-MainShortcutPath)"
Set-ToggleShortcut $exe
Write-Result OK "起動・終了キー Ctrl+Alt+F11 を登録しました: $(Get-ToggleShortcutPath)"

# 5. 旧スクリプトのショートカットを退避
$legacy = @(Get-LegacyStartupShortcuts)
if ($legacy.Count -gt 0) {
    $backup = Join-Path $script:RepoRoot 'local\backup\startup'
    if (-not (Test-Path -LiteralPath $backup)) { New-Item -ItemType Directory -Path $backup -Force | Out-Null }
    foreach ($item in $legacy) {
        Move-Item -LiteralPath $item.Path -Destination (Join-Path $backup $item.Name) -Force
        Write-Result OK "旧ショートカットを退避しました: $($item.Name) → local\backup\startup\"
    }
}

# 6. 起動
if ($NoStart) {
    Write-Result INFO '-NoStart のため起動していません。次回ログオン時から有効になります。'
    exit 0
}
foreach ($process in @(Get-AhkProcesses 'F13_14_20251116.ahk')) {
    Stop-Process -Id $process.ProcessId -Force
    Write-Result OK "旧キーボードスクリプトを停止しました (PID $($process.ProcessId))"
}
$doctor = Join-Path $PSScriptRoot 'doctor.ps1'
& $doctor -BeforeStart
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
if ($Interactive -and @(Get-AhkProcesses $mainScript).Count -gt 0) {
    Write-Result INFO '起動中の aoto-hk はそのままにします。'
} else {
    Start-Process -FilePath $exe -ArgumentList "`"$mainScript`"" -WorkingDirectory $script:RepoRoot
    Start-Sleep -Seconds 4
}

# 7. 確認
Write-Host ''
& $doctor
exit $LASTEXITCODE
