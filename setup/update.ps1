# GitHub から最新を取り込む。トレイメニューの「更新を取り込む」から呼ばれる。
# 取得した版の構文を一時フォルダで検証し、通ったときだけ取り込む。
# 通らなければ作業フォルダには一切触れないので、今の版のまま動き続ける。
#
# 終了コード: 0 = 取り込んだ（呼び出し側が再読込する） / 3 = すでに最新 / 1 = 失敗
param()

. (Join-Path $PSScriptRoot 'common.ps1')

function Stop-WithMessage {
    param([string]$Level, [string]$Text, [int]$Code)
    Write-Result $Level $Text
    Wait-BeforeClose
    exit $Code
}

if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Stop-WithMessage NG 'git が見つかりません。' 1 }
$exe = Resolve-AhkExe
if (-not $exe) { Stop-WithMessage NG 'AutoHotkey v2 が見つかりません。' 1 }

# git は進行状況を標準エラーに出すので、ここからはエラーで止めず終了コードで判断する。
$ErrorActionPreference = 'Continue'
$root = $script:RepoRoot

$branch = (& git -C $root rev-parse --abbrev-ref HEAD 2>$null)
if ($LASTEXITCODE -ne 0 -or -not $branch) { Stop-WithMessage NG 'ブランチを確認できません。' 1 }
$remote = "origin/$branch"

Write-Host "GitHub から取得します ($remote) ..."
& git -C $root fetch origin 2>&1 | ForEach-Object { Write-Host "  $_" }
if ($LASTEXITCODE -ne 0) { Stop-WithMessage NG '取得に失敗しました。ネットワークを確認してください。' 1 }

$localHead = (& git -C $root rev-parse HEAD)
$remoteHead = (& git -C $root rev-parse $remote 2>$null)
if ($LASTEXITCODE -ne 0 -or -not $remoteHead) { Stop-WithMessage NG "$remote が見つかりません。" 1 }
if ($localHead -eq $remoteHead) { Stop-WithMessage INFO 'すでに最新です。' 3 }

& git -C $root merge-base --is-ancestor HEAD $remote
if ($LASTEXITCODE -ne 0) {
    Stop-WithMessage NG 'この PC にだけあるコミットがあり、そのままでは取り込めません。先にプッシュするか、手動で統合してください。' 1
}

Write-Host ''
Write-Host '取り込む変更:'
& git -C $root log --oneline "HEAD..$remote" | ForEach-Object { Write-Host "  $_" }
Write-Host ''

# 取得した版を一時フォルダに展開して検証する。
$temp = Join-Path $env:TEMP ("aoto-hk-verify-" + [guid]::NewGuid().ToString('N'))
& git -C $root worktree add --detach $temp $remoteHead 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) { Stop-WithMessage NG '検証用フォルダを作れませんでした。' 1 }
$syntax = Test-AhkSyntax $exe (Join-Path $temp 'main.ahk')
& git -C $root worktree remove --force $temp 2>&1 | Out-Null
if (-not $syntax.Ok) {
    Stop-WithMessage NG "取得した版に構文エラーがあるため、取り込みません。今の版のまま動き続けます。`n$($syntax.Message)" 1
}
Write-Result OK '取得した版の構文'

& git -C $root merge --ff-only $remote 2>&1 | ForEach-Object { Write-Host "  $_" }
if ($LASTEXITCODE -ne 0) {
    Stop-WithMessage NG '取り込めませんでした。未コミットの変更と重なっている可能性があります。' 1
}

Write-Result OK '取り込みました。閉じると再読込します。'
Wait-BeforeClose
exit 0
