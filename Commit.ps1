Clear-Host
Set-StrictMode -Version Latest

if(-not $PSScriptRoot) { throw "Run this from the saved .ps1 file, not by pasting it. Stopped." }

$messageFile = Join-Path $PSScriptRoot "CommitMessage.txt"
$root = git -C $PSScriptRoot rev-parse --show-toplevel

if($LASTEXITCODE -ne 0) { throw "This script is not inside a git repository. Stopped." }

function Run
{
    # --------------------------------------------------
    # git writes progress and remote messages to stderr;
    # show them as plain text so PowerShell does not report them as errors.

    # git writes progress and remote messages to stderr. A session that sets $ErrorActionPreference to Stop turns the first such line into a
    # terminating error, which ended this script early. Inside this function only, let those lines through as plain text; the exit code decides.
    $ErrorActionPreference = 'Continue'
    git -C $root @args 2>&1 | ForEach-Object { "$_" }

    if($LASTEXITCODE -ne 0)
    {
        throw "git $args failed (exit code $LASTEXITCODE). Stopped."
    }
}

# ---------------------
# Check before touching

$branch = git -C $root branch --show-current

if(-not $branch) { throw "Not on a branch (detached HEAD). Switch to your working branch. Stopped." }

$message = if(Test-Path $messageFile) { (Get-Content $messageFile -Raw).Trim() } else { "" }

if(-not $message) { throw "Write the message (for example 1670, ATP) in CommitMessage.txt first. Stopped." }

# ------------
# Commit, push

Run add .

$staged = @(git -C $root diff --cached --name-only)

if($staged.Count -eq 0)
{
    Write-Host "Nothing to commit. CommitMessage.txt was left as it is."
}
else
{
    $bad = @($staged | Where-Object { $_ -match '(^|/)(bin|obj|\.vs)/' })

    if($bad.Count -gt 0)
    {
        Run reset
        throw "Build output would be committed (for example: $(($bad | Select-Object -First 3) -join ', ')). Check .gitignore. Nothing was committed. Stopped."
    }

    # -F reads the message from the file. Passing it with -m breaks on double quotes in Windows PowerShell 5.1.
    Run commit -F $messageFile
    Run push -u origin $branch

    Clear-Content -Path $messageFile
}

Run status --short --branch