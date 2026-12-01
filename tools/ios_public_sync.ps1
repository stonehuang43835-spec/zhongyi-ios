# 把主仓的 iOS 源码同步到公开 CI 仓库（zhongyi-ios）。
#
# 用法（在 D:\DSH\zhongyi 下）：
#   powershell -File tools\ios_public_sync.ps1                  # 只同步+编译
#   powershell -File tools\ios_public_sync.ps1 -Shots           # 同步+编译+截图
#   powershell -File tools\ios_public_sync.ps1 -Shots -Message "自定义提交信息"
#
# 说明：公开仓库只放 hardware/ios 与 .github/workflows/ios.yml；
#       本脚本用 worktree 操作，不会碰到主工作区（主仓根目录有 8GB 未跟踪文件，
#       绝不能在根目录跑 git add -A）。

param(
    [switch]$Shots,
    [string]$Message = ""
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$worktree = Join-Path (Split-Path -Parent $repo) '_ios_pub'
$branch = 'public-ios'
$remote = 'ios-public'

if (-not $Message) {
    $Message = if ($Shots) { 'ci: 同步 iOS 源码并截图 [shots]' } else { 'ci: 同步 iOS 源码' }
} elseif ($Shots -and $Message -notmatch '\[shots\]') {
    $Message = "$Message [shots]"
}

Push-Location $repo
try {
    git worktree remove --force $worktree 2>$null | Out-Null
    if (Test-Path $worktree) { Remove-Item $worktree -Recurse -Force }

    git worktree add $worktree $branch | Out-Null
    Push-Location $worktree
    try {
        git checkout master -- hardware/ios .github/workflows/ios.yml
        git add hardware/ios .github/workflows/ios.yml
        $diff = git status --porcelain
        if (-not $diff) {
            Write-Host '没有变化，跳过推送。'
        } else {
            git -c user.name='ci-bot' -c user.email='ci-bot@users.noreply.github.com' commit -q -m $Message
            git push $remote HEAD:main
            Write-Host "已推送：$Message"
        }
    } finally {
        Pop-Location
        git worktree remove --force $worktree | Out-Null
    }
} finally {
    Pop-Location
}
