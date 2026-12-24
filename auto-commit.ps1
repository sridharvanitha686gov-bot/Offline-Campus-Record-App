param(
    [string]$Branch = "total-app",
    [int]$IntervalSeconds = 30
)

function Get-StatusText {
    $result = & git status --porcelain --untracked-files=all
    if ($LASTEXITCODE -ne 0) {
        throw "Could not read Git status."
    }
    return ($result -join "`n")
}

$root = & git rev-parse --show-toplevel
if ($LASTEXITCODE -ne 0) {
    throw "Run this script inside the cloned Git repository."
}

$currentBranch = (& git branch --show-current).Trim()
if ($currentBranch -ne $Branch) {
    throw "You are on '$currentBranch'. Switch with: git switch $Branch"
}

Write-Host "Watching branch '$Branch'. Press Ctrl+C to stop."

while ($true) {
    Start-Sleep -Seconds $IntervalSeconds
    $statusBefore = Get-StatusText

    if ([string]::IsNullOrWhiteSpace($statusBefore)) {
        & git pull --rebase origin $Branch
        if ($LASTEXITCODE -ne 0) {
            Write-Warning "Pull failed or a conflict needs resolving. Stopping."
            break
        }

        $ahead = (& git rev-list --count "origin/$Branch..HEAD").Trim()
        if ([int]$ahead -gt 0) {
            & git push origin "HEAD:$Branch"
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "Push failed. Check Git status and resolve the issue."
                break
            }
        }
        continue
    }

    Start-Sleep -Seconds 3
    $statusAfter = Get-StatusText
    if ($statusBefore -ne $statusAfter) {
        Write-Host "Changes are still being made; waiting."
        continue
    }

    & git add --all
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Could not stage changes."
        continue
    }

    & git diff --cached --quiet
    if ($LASTEXITCODE -eq 0) {
        continue
    }

    $stamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    & git commit -m "Auto-commit: $stamp"
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Commit failed."
        continue
    }

    & git push origin "HEAD:$Branch"
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Push failed. Check Git status."
        break
    }

    Write-Host "Committed and pushed changes."
}
