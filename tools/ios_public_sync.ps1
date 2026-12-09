# Sync iOS sources from the private main repo to the public CI repo (zhongyi-ios).
#
# Usage (run from D:\DSH\zhongyi):
#   powershell -File tools\ios_public_sync.ps1                 # sync + build only
#   powershell -File tools\ios_public_sync.ps1 -Shots          # sync + build + screenshots
#   powershell -File tools\ios_public_sync.ps1 -Shots -Message "custom message"
#
# The public repo only carries hardware/ios and the two iOS workflows (ios.yml / ios-release.yml).
# This script uses a throwaway worktree, so it never touches the main working tree
# (the repo root holds ~8 GB of untracked files; never run `git add -A` there).

param(
    [switch]$Shots,
    [string]$Message = ""
)

$ErrorActionPreference = 'Continue'
$repo = Split-Path -Parent $PSScriptRoot
$worktree = Join-Path (Split-Path -Parent $repo) '_ios_pub'
$branch = 'public-ios'
$remote = 'ios-public'

if (-not $Message) {
    $Message = if ($Shots) { 'ci: sync iOS sources and capture screenshots [shots]' } else { 'ci: sync iOS sources' }
} elseif ($Shots -and $Message -notmatch '\[shots\]') {
    $Message = "$Message [shots]"
}

Push-Location $repo
try {
    git worktree remove --force $worktree 2>$null | Out-Null
    if (Test-Path $worktree) { Remove-Item $worktree -Recurse -Force }

    git worktree add $worktree $branch 2>$null | Out-Null
    Push-Location $worktree
    try {
        $syncPaths = @(
            'hardware/ios',
            '.github/workflows/ios.yml',
            '.github/workflows/ios-release.yml',
            '.github/workflows/ios-ops.yml',
            'tools/asc_signing.py',
            'tools/asc_finalize_build.py',
            'tools/asc_status.py',
            'tools/asc_appstore.py',
            'tools/submit_app_store.py'
        )
        git checkout master -- @syncPaths 2>$null
        git add @syncPaths
        $diff = git status --porcelain
        if (-not $diff -and $Shots) {
            # A commit that touches no path is filtered out by the workflow path filter,
            # so for a screenshot-only run we touch a marker in the iOS README.
            Add-Content -Path 'hardware/ios/LingdongKangyang/README.md' -Value "<!-- shots $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') -->"
            git add hardware/ios/LingdongKangyang/README.md
            $diff = git status --porcelain
        }
        if (-not $diff) {
            Write-Host 'No changes; nothing to push.'
        } else {
            git -c user.name=ci-bot -c user.email=ci-bot@users.noreply.github.com commit -q -m $Message
            git push $remote HEAD:main 2>&1 | Select-Object -Last 1
            Write-Host "Pushed: $Message"
        }
    } finally {
        Pop-Location
        git worktree remove --force $worktree 2>$null | Out-Null
    }
} finally {
    Pop-Location
}
